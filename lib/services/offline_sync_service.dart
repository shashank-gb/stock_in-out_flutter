import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class SyncOperation {
  final String opId;
  final String type; // CREATE_PRODUCT, UPDATE_PRODUCT, CREATE_TRANSACTION, UPDATE_TRANSACTION, DELETE_TRANSACTION, ADJUST_STOCK
  final String endpoint;
  final String method;
  final Map<String, dynamic> payload;
  final String? tempId;
  final DateTime createdAt;
  final String status; // "pending", "syncing", "failed"
  final String? errorMessage;

  SyncOperation({
    required this.opId,
    required this.type,
    required this.endpoint,
    required this.method,
    required this.payload,
    this.tempId,
    required this.createdAt,
    this.status = 'pending',
    this.errorMessage,
  });

  Map<String, dynamic> toJson() => {
        'opId': opId,
        'type': type,
        'endpoint': endpoint,
        'method': method,
        'payload': payload,
        'tempId': tempId,
        'createdAt': createdAt.toIso8601String(),
        'status': status,
        'errorMessage': errorMessage,
      };

  factory SyncOperation.fromJson(Map<String, dynamic> json) => SyncOperation(
        opId: json['opId'] as String? ?? const Uuid().v4(),
        type: json['type'] as String? ?? 'CREATE_PRODUCT',
        endpoint: json['endpoint'] as String? ?? '/products',
        method: json['method'] as String? ?? 'POST',
        payload: Map<String, dynamic>.from(json['payload'] as Map? ?? {}),
        tempId: json['tempId'] as String?,
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
            : DateTime.now(),
        status: json['status'] as String? ?? 'pending',
        errorMessage: json['errorMessage'] as String?,
      );

  SyncOperation copyWith({
    String? status,
    String? errorMessage,
    Map<String, dynamic>? payload,
    String? endpoint,
  }) =>
      SyncOperation(
        opId: opId,
        type: type,
        endpoint: endpoint ?? this.endpoint,
        method: method,
        payload: payload ?? this.payload,
        tempId: tempId,
        createdAt: createdAt,
        status: status ?? this.status,
        errorMessage: errorMessage ?? this.errorMessage,
      );
}

class OfflineSyncEngine {
  static final OfflineSyncEngine _instance = OfflineSyncEngine._internal();
  factory OfflineSyncEngine() => _instance;
  OfflineSyncEngine._internal();

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  VoidCallback? onSyncCompleted;

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  void initAutoSync(Dio dio) {
    _connectivitySubscription?.cancel();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((results) async {
      final isOnlineNow = !results.contains(ConnectivityResult.none);
      if (isOnlineNow && !_isSyncing) {
        await syncPendingOperations(dio);
      }
    });
  }

  void dispose() {
    _connectivitySubscription?.cancel();
  }

  Future<bool> checkOnline() async {
    final results = await _connectivity.checkConnectivity();
    return !results.contains(ConnectivityResult.none);
  }

  // --- LOCAL SNAPSHOT STORAGE ---

  Future<void> saveSnapshot(String key, List<Map<String, dynamic>> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(items));
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> loadSnapshot(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw != null && raw.isNotEmpty) {
        final List list = jsonDecode(raw);
        return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    return [];
  }

  // --- OUTBOX QUEUE MANAGEMENT ---

  Future<List<SyncOperation>> getQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('pending_sync_ops');
      if (raw != null && raw.isNotEmpty) {
        final List list = jsonDecode(raw);
        return list.map((e) => SyncOperation.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _saveQueue(List<SyncOperation> queue) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = queue.map((e) => e.toJson()).toList();
      await prefs.setString('pending_sync_ops', jsonEncode(list));
    } catch (_) {}
  }

  Future<void> enqueueOperation(SyncOperation op) async {
    final queue = await getQueue();
    queue.add(op);
    await _saveQueue(queue);
  }

  Future<void> discardOperation(String opId) async {
    final queue = await getQueue();
    queue.removeWhere((o) => o.opId == opId);
    await _saveQueue(queue);
  }

  Future<void> retryFailedOperations(Dio dio) async {
    final queue = await getQueue();
    final updated = queue.map((o) => o.status == 'failed' ? o.copyWith(status: 'pending', errorMessage: null) : o).toList();
    await _saveQueue(updated);
    await syncPendingOperations(dio);
  }

  // --- FIFO REPLAY LOOP WITH ID REMAPPING ---

  Future<void> syncPendingOperations(Dio dio) async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      final isOnlineNow = await checkOnline();
      if (!isOnlineNow) {
        _isSyncing = false;
        return;
      }

      final idMap = <String, String>{}; // Map tempId -> realId
      List<SyncOperation> queue = await getQueue();

      int i = 0;
      while (i < queue.length) {
        var op = queue[i];

        if (op.status == 'failed') {
          i++;
          continue; // Skip failed items in replay loop
        }

        // Remap any tempId references in payload or endpoint
        var updatedPayload = Map<String, dynamic>.from(op.payload);
        var updatedEndpoint = op.endpoint;

        idMap.forEach((tempId, realId) {
          if (updatedEndpoint.contains(tempId)) {
            updatedEndpoint = updatedEndpoint.replaceAll(tempId, realId);
          }
          if (updatedPayload['productId'] == tempId) {
            updatedPayload['productId'] = realId;
          }
          if (updatedPayload['product_id'] == tempId) {
            updatedPayload['product_id'] = realId;
          }
          if (updatedPayload['items'] is List) {
            final itemsList = (updatedPayload['items'] as List).map((item) {
              if (item is Map && (item['productId'] == tempId || item['product_id'] == tempId)) {
                final m = Map<String, dynamic>.from(item);
                if (m.containsKey('productId')) m['productId'] = realId;
                if (m.containsKey('product_id')) m['product_id'] = realId;
                return m;
              }
              return item;
            }).toList();
            updatedPayload['items'] = itemsList;
          }
        });

        op = op.copyWith(payload: updatedPayload, endpoint: updatedEndpoint, status: 'syncing');
        queue[i] = op;
        await _saveQueue(queue);

        try {
          Response response;
          final options = Options(
            method: op.method,
            headers: {
              'Content-Type': 'application/json',
              'X-Idempotency-Key': op.opId,
            },
          );

          if (op.method == 'POST') {
            response = await dio.post(op.endpoint, data: op.payload, options: options);
          } else if (op.method == 'PATCH') {
            response = await dio.patch(op.endpoint, data: op.payload, options: options);
          } else if (op.method == 'PUT') {
            response = await dio.put(op.endpoint, data: op.payload, options: options);
          } else if (op.method == 'DELETE') {
            response = await dio.delete(op.endpoint, options: options);
          } else {
            response = await dio.get(op.endpoint, options: options);
          }

          if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
            // Check if server returned a real ID for an offline-created product
            if (op.tempId != null && response.data != null) {
              final dynamic data = response.data;
              final Map<String, dynamic> resMap = (data is Map && data.containsKey('data') && data['data'] is Map)
                  ? Map<String, dynamic>.from(data['data'] as Map)
                  : (data is Map ? Map<String, dynamic>.from(data) : {});
              final realId = resMap['id']?.toString();
              if (realId != null && realId.isNotEmpty && realId != op.tempId) {
                idMap[op.tempId!] = realId;
                await _remapLocalSnapshotProduct(op.tempId!, realId);
              }
            }

            // Successfully processed! Remove from queue
            queue.removeAt(i);
            await _saveQueue(queue);
            continue; // Continue to next item without incrementing i
          } else {
            // Unhandled status code -> mark failed
            queue[i] = op.copyWith(status: 'failed', errorMessage: 'Server status ${response.statusCode}');
            await _saveQueue(queue);
            i++;
          }
        } on DioException catch (e) {
          final isNetworkIssue = e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.sendTimeout ||
              e.type == DioExceptionType.receiveTimeout ||
              e.type == DioExceptionType.connectionError ||
              e.error is SocketException;

          if (isNetworkIssue) {
            // Pause loop on network loss; keep item pending
            queue[i] = op.copyWith(status: 'pending');
            await _saveQueue(queue);
            break;
          } else {
            // Business logic failure (e.g. 400 / 409) -> mark failed
            var msg = e.message ?? 'HTTP Error ${e.response?.statusCode}';
            if (e.response?.data is Map && e.response?.data['message'] != null) {
              msg = e.response?.data['message'].toString() ?? msg;
            }
            queue[i] = op.copyWith(status: 'failed', errorMessage: msg);
            await _saveQueue(queue);
            i++;
          }
        } catch (e) {
          queue[i] = op.copyWith(status: 'failed', errorMessage: e.toString());
          await _saveQueue(queue);
          i++;
        }
      }
    } finally {
      _isSyncing = false;
      onSyncCompleted?.call();
    }
  }

  Future<void> _remapLocalSnapshotProduct(String tempId, String realId) async {
    try {
      final snapshot = await loadSnapshot('cached_products');
      var changed = false;
      final updated = snapshot.map((p) {
        if (p['id'] == tempId) {
          changed = true;
          final copy = Map<String, dynamic>.from(p);
          copy['id'] = realId;
          return copy;
        }
        return p;
      }).toList();
      if (changed) {
        await saveSnapshot('cached_products', updated);
      }
    } catch (_) {}
  }
}
