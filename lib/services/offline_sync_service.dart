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
  Timer? _healthCheckTimer;
  Timer? _debounceTimer;

  VoidCallback? onSyncCompleted;
  VoidCallback? onReachabilityChanged;

  bool _isOnline = true;
  bool get isOnline => _isOnline;

  String _reachabilityReason = 'Online';
  String get reachabilityReason => _reachabilityReason;

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  void initAutoSync(Dio dio) {
    _connectivitySubscription?.cancel();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((results) async {
      final hasConnection = !results.contains(ConnectivityResult.none);
      if (!hasConnection) {
        updateReachability(false, 'No internet');
      } else {
        await probeServerHealth(dio);
      }
    });

    _startHealthCheckTimer(dio);
  }

  void _startHealthCheckTimer(Dio dio) {
    _healthCheckTimer?.cancel();
    _healthCheckTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      final queue = await getQueue();
      final hasPending = queue.any((o) => o.status == 'pending');
      if (hasPending || !_isOnline) {
        await probeServerHealth(dio);
      }
    });
  }

  void dispose() {
    _connectivitySubscription?.cancel();
    _healthCheckTimer?.cancel();
    _debounceTimer?.cancel();
  }

  void updateReachability(bool online, String reason) {
    if (_isOnline != online || _reachabilityReason != reason) {
      _isOnline = online;
      _reachabilityReason = reason;
      onReachabilityChanged?.call();
    }
  }

  Future<bool> probeServerHealth(Dio dio) async {
    try {
      final results = await _connectivity.checkConnectivity();
      if (results.contains(ConnectivityResult.none)) {
        updateReachability(false, 'No internet');
        return false;
      }

      final response = await dio.get(
        '/products',
        options: Options(
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
        ),
      );

      if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
        final wasOffline = !_isOnline;
        updateReachability(true, 'Online');
        if (wasOffline || (await getQueue()).any((o) => o.status == 'pending')) {
          _scheduleDebouncedSync(dio);
        }
        return true;
      } else {
        updateReachability(false, 'Server unreachable (${response.statusCode})');
        return false;
      }
    } catch (_) {
      updateReachability(false, 'Server unreachable');
      return false;
    }
  }

  void _scheduleDebouncedSync(Dio dio) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 2), () async {
      await syncPendingOperations(dio);
    });
  }

  Future<bool> checkOnline() async {
    final results = await _connectivity.checkConnectivity();
    if (results.contains(ConnectivityResult.none)) return false;
    return _isOnline;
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

  // --- PERSISTED TEMP ID RESOLUTION MAP ---

  Future<Map<String, String>> getResolvedIdsMap() => _loadResolvedIds();

  Future<Map<String, String>> _loadResolvedIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('resolved_temp_ids');
      if (raw != null && raw.isNotEmpty) {
        final Map map = jsonDecode(raw);
        return map.map((k, v) => MapEntry(k.toString(), v.toString()));
      }
    } catch (_) {}
    return {};
  }

  Future<void> _saveResolvedIds(Map<String, String> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('resolved_temp_ids', jsonEncode(map));
    } catch (_) {}
  }

  Map<String, dynamic> _sanitizePayload(
    Map<String, dynamic> rawPayload,
    Map<String, String> resolvedIds,
    List<Map<String, dynamic>> cachedProducts,
  ) {
    final Map<String, dynamic> payload = Map<String, dynamic>.from(rawPayload);

    String resolveId(String candidateId) {
      if (!candidateId.startsWith('local_')) return candidateId;
      if (resolvedIds.containsKey(candidateId)) return resolvedIds[candidateId]!;

      final name = payload['name'] ?? payload['productName'] ?? payload['product_name'];
      final sku = payload['sku'];

      for (final p in cachedProducts) {
        final pId = p['id']?.toString() ?? '';
        if (pId.isNotEmpty && !pId.startsWith('local_')) {
          if (sku != null && p['sku'] == sku) return pId;
          if (name != null && p['name'] == name) return pId;
        }
      }
      return candidateId;
    }

    if (payload.containsKey('productId') && payload['productId'] is String) {
      payload['productId'] = resolveId(payload['productId'] as String);
    }
    if (payload.containsKey('product_id') && payload['product_id'] is String) {
      payload['product_id'] = resolveId(payload['product_id'] as String);
    }

    if (payload['items'] is List) {
      final List items = payload['items'] as List;
      final List<Map<String, dynamic>> sanitizedItems = [];
      for (final item in items) {
        if (item is Map) {
          final m = Map<String, dynamic>.from(item);
          if (m.containsKey('productId') && m['productId'] is String) {
            final pid = m['productId'] as String;
            if (pid.startsWith('local_')) {
              m['productId'] = resolveId(pid);
            }
          }
          if (m.containsKey('product_id') && m['product_id'] is String) {
            final pid = m['product_id'] as String;
            if (pid.startsWith('local_')) {
              m['product_id'] = resolveId(pid);
            }
          }
          sanitizedItems.add(m);
        } else {
          sanitizedItems.add(Map<String, dynamic>.from(item as Map));
        }
      }
      payload['items'] = sanitizedItems;
    }

    return payload;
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
    onReachabilityChanged?.call();
  }

  Future<void> discardOperation(String opId) async {
    final queue = await getQueue();
    queue.removeWhere((o) => o.opId == opId);
    await _saveQueue(queue);
    onReachabilityChanged?.call();
  }

  Future<void> retryFailedOperations(Dio dio) async {
    final queue = await getQueue();
    final updated = queue.map((o) => o.status == 'failed' ? o.copyWith(status: 'pending', errorMessage: null) : o).toList();
    await _saveQueue(updated);
    await syncPendingOperations(dio);
  }

  // --- FIFO REPLAY LOOP WITH ID REMAPPING & SYNC ORDER ENFORCEMENT ---

  Future<void> syncPendingOperations(Dio dio) async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      final healthy = await probeServerHealth(dio);
      if (!healthy) {
        _isSyncing = false;
        return;
      }

      final resolvedIds = await _loadResolvedIds();
      final cachedProducts = await loadSnapshot('cached_products');
      List<SyncOperation> queue = await getQueue();

      // Enforce Sync Order: CREATE_PRODUCT operations run first!
      queue.sort((a, b) {
        if (a.type == 'CREATE_PRODUCT' && b.type != 'CREATE_PRODUCT') return -1;
        if (a.type != 'CREATE_PRODUCT' && b.type == 'CREATE_PRODUCT') return 1;
        return a.createdAt.compareTo(b.createdAt);
      });

      int i = 0;
      while (i < queue.length) {
        var op = queue[i];

        if (op.status == 'failed') {
          i++;
          continue; // Skip failed items in replay loop
        }

        // Sanitize endpoint & payload
        var sanitizedEndpoint = op.endpoint;
        resolvedIds.forEach((tempId, realId) {
          if (sanitizedEndpoint.contains(tempId)) {
            sanitizedEndpoint = sanitizedEndpoint.replaceAll(tempId, realId);
          }
        });

        var sanitizedPayload = _sanitizePayload(op.payload, resolvedIds, cachedProducts);

        op = op.copyWith(payload: sanitizedPayload, endpoint: sanitizedEndpoint, status: 'syncing');
        queue[i] = op;
        await _saveQueue(queue);

        try {
          Response response;
          final options = Options(
            method: op.method,
            sendTimeout: const Duration(seconds: 6),
            receiveTimeout: const Duration(seconds: 6),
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
              if (realId != null && realId.isNotEmpty && !realId.startsWith('local_')) {
                resolvedIds[op.tempId!] = realId;
                await _saveResolvedIds(resolvedIds);
                await _remapLocalSnapshotProduct(op.tempId!, realId);

                // Immediately rewrite all remaining queued operations with realId
                for (int k = i + 1; k < queue.length; k++) {
                  var itemOp = queue[k];
                  var ep = itemOp.endpoint.replaceAll(op.tempId!, realId);
                  var payload = _sanitizePayload(itemOp.payload, resolvedIds, cachedProducts);
                  queue[k] = itemOp.copyWith(endpoint: ep, payload: payload);
                }
                await _saveQueue(queue);
              }
            }

            // Successfully processed! Remove from queue
            queue.removeAt(i);
            await _saveQueue(queue);
            continue; // Continue to next item without incrementing i
          } else if (response.statusCode == 409) {
            // Conflict / Already processed by server via idempotency key -> Treat as success
            queue.removeAt(i);
            await _saveQueue(queue);
            continue;
          } else {
            // Unhandled status code -> mark failed
            queue[i] = op.copyWith(status: 'failed', errorMessage: 'Server status ${response.statusCode}');
            await _saveQueue(queue);
            i++;
          }
        } on DioException catch (e) {
          final isNetworkOrServerDown = e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.sendTimeout ||
              e.type == DioExceptionType.receiveTimeout ||
              e.type == DioExceptionType.connectionError ||
              e.error is SocketException ||
              (e.response != null && (e.response!.statusCode == 502 || e.response!.statusCode == 503 || e.response!.statusCode == 504));

          if (isNetworkOrServerDown) {
            // Pause loop on network or server-down; keep item pending
            updateReachability(false, 'Server unreachable');
            queue[i] = op.copyWith(status: 'pending');
            await _saveQueue(queue);
            break;
          } else {
            // Business logic failure (e.g. 400 / 422) -> mark failed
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
      onReachabilityChanged?.call();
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
