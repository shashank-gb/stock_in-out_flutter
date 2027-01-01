import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/ai_chat_response.dart';
import '../models/product.dart';
import '../services/offline_sync_service.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

abstract class StoreRepository {
  Future<Map<String, List<String>>> getAttributes({bool forceRefresh = false});
  Future<List<Product>> getProducts({bool forceRefresh = false});
  Future<Product> addProduct(Product product);
  Future<Product> updateProduct(String id, Map<String, dynamic> updates);
  Future<List<LedgerEntry>> createTransaction(TransactionRequest request);
  Future<List<TransactionEvent>> getTransactionEvents({bool forceRefresh = false});
  Future<TransactionEvent> updateTransactionEvent(String id, Map<String, dynamic> updates);
  Future<bool> deleteTransactionEvent(String id);
  Future<LedgerEntry> adjustStock(String productId, double delta, String reason);
  Future<List<LedgerEntry>> getLedger({bool forceRefresh = false});
  Stream<String> chatWithAgent(String message);
  Future<AiChatResponse> askAi(String question, {String language = 'en'});
}

class MockStoreRepository implements StoreRepository {
  late final List<String> _materials;
  late final List<String> _brands;
  late final List<Product> _products;
  late final List<TransactionEvent> _transactionEvents;
  late final List<LedgerEntry> _ledger;

  MockStoreRepository({bool isEmpty = false}) {
    if (isEmpty) {
      _materials = [];
      _brands = [];
      _products = [];
      _transactionEvents = [];
      _ledger = [];
    } else {
      _materials = [
        'Stainless Steel',
        'Brass',
        'Copper',
        'Aluminium',
        'Cast Iron',
      ];

      _brands = [
        'Local / Unbranded',
        'Prestige',
        'Hawkins',
        'Vinod',
        'Butterfly',
      ];

      _products = [
        const Product(
          id: 'p_101',
          name: 'Gejje Kadhai (Davangere)',
          material: 'Brass',
          brand: 'Local / Unbranded',
          size: '2.500 kg',
          modelName: 'Heavy Cast',
          unit: UnitType.kg,
          costPrice: 620.0,
          sellingPrice: 740.0,
          currentStock: 14.500,
          minStockAlert: 5.000,
          isActive: true,
          version: 1,
        ),
        const Product(
          id: 'p_102',
          name: 'Triply Deep Kadhai',
          material: 'Stainless Steel',
          brand: 'Hawkins',
          size: '24cm',
          modelName: 'Futura',
          unit: UnitType.pcs,
          costPrice: 850.0,
          sellingPrice: 1100.0,
          currentStock: 18.0,
          minStockAlert: 5.0,
          isActive: true,
          version: 1,
        ),
        const Product(
          id: 'p_103',
          name: 'Bottom Saucepan',
          material: 'Copper',
          brand: 'Vinod',
          size: '1.5L',
          modelName: 'Platina',
          unit: UnitType.pcs,
          costPrice: 550.0,
          sellingPrice: 720.0,
          currentStock: 3.0,
          minStockAlert: 6.0,
          isActive: true,
          version: 1,
        ),
        const Product(
          id: 'p_104',
          name: 'Outer Lid Cooker',
          material: 'Aluminium',
          brand: 'Prestige',
          size: '5 Litre',
          modelName: 'Popular',
          unit: UnitType.pcs,
          costPrice: 1250.0,
          sellingPrice: 1550.0,
          currentStock: 8.0,
          minStockAlert: 4.0,
          isActive: true,
          version: 1,
        ),
        const Product(
          id: 'p_105',
          name: 'Seasoned Dosa Tawa',
          material: 'Cast Iron',
          brand: 'Local / Unbranded',
          size: '30cm',
          modelName: 'Classic',
          unit: UnitType.pcs,
          costPrice: 480.0,
          sellingPrice: 680.0,
          currentStock: 2.0,
          minStockAlert: 5.0,
          isActive: true,
          version: 1,
        ),
        const Product(
          id: 'p_106',
          name: 'Dinner Plates Set (Pack of 6)',
          material: 'Stainless Steel',
          brand: 'Butterfly',
          size: 'Large',
          modelName: 'Imperial',
          unit: UnitType.pkt,
          costPrice: 920.0,
          sellingPrice: 1250.0,
          currentStock: 12.0,
          minStockAlert: 4.0,
          isActive: true,
          version: 1,
        ),
      ];

      _transactionEvents = [
        TransactionEvent(
          id: 'evt_1041',
          billNumber: 'BILL-1041',
          type: LedgerType.sale,
          partyName: 'Sri Renuka Temple Stores',
          date: DateTime.now().subtract(const Duration(hours: 2)),
          totalAmount: 1850.0,
          items: const [
            TransactionEventItem(
              productId: 'p_101',
              productName: 'Gejje Kadhai (Davangere)',
              quantity: 2.500,
              unit: UnitType.kg,
              unitPrice: 740.0,
              lineTotal: 1850.0,
            ),
          ],
        ),
        TransactionEvent(
          id: 'evt_1042',
          billNumber: 'INV-882',
          type: LedgerType.purchase,
          partyName: 'Harihar Brass Foundry',
          date: DateTime.now().subtract(const Duration(hours: 5)),
          totalAmount: 8500.0,
          items: const [
            TransactionEventItem(
              productId: 'p_102',
              productName: 'Triply Deep Kadhai',
              quantity: 10.0,
              unit: UnitType.pcs,
              unitPrice: 850.0,
              lineTotal: 8500.0,
            ),
          ],
        ),
        TransactionEvent(
          id: 'evt_1043',
          billNumber: 'ADJ-103',
          type: LedgerType.adjustment,
          partyName: null,
          date: DateTime.now().subtract(const Duration(hours: 1)),
          note: 'Damaged / Dented',
          totalAmount: 370.0,
          items: const [
            TransactionEventItem(
              productId: 'p_101',
              productName: 'Gejje Kadhai (Davangere)',
              quantity: -0.500,
              unit: UnitType.kg,
              unitPrice: 740.0,
              lineTotal: 370.0,
            ),
          ],
        ),
      ];

      _ledger = [
        LedgerEntry(
          id: 'l_501',
          transactionId: 'evt_1041',
          productId: 'p_101',
          productName: 'Gejje Kadhai (Davangere)',
          type: LedgerType.sale,
          quantity: 2.500,
          unit: UnitType.kg,
          unitPrice: 740.0,
          amount: 1850.0,
          timestamp: DateTime.now().subtract(const Duration(hours: 2)),
          note: 'Party: Sri Renuka Temple Stores',
        ),
        LedgerEntry(
          id: 'l_502',
          transactionId: 'evt_1042',
          productId: 'p_102',
          productName: 'Triply Deep Kadhai',
          type: LedgerType.purchase,
          quantity: 10.0,
          unit: UnitType.pcs,
          unitPrice: 850.0,
          amount: 8500.0,
          timestamp: DateTime.now().subtract(const Duration(hours: 5)),
          note: 'Supplier invoice #INV-882',
        ),
        LedgerEntry(
          id: 'l_503',
          transactionId: 'evt_1043',
          productId: 'p_101',
          productName: 'Gejje Kadhai (Davangere)',
          type: LedgerType.adjustment,
          quantity: 0.500,
          unit: UnitType.kg,
          unitPrice: 740.0,
          amount: 370.0,
          timestamp: DateTime.now().subtract(const Duration(hours: 1)),
          note: 'Damaged / Dented',
        ),
      ];
    }
  }

  @override
  Future<Map<String, List<String>>> getAttributes({bool forceRefresh = false}) async {
    await Future.delayed(const Duration(milliseconds: 30));
    return {
      'materials': List.unmodifiable(_materials),
      'brands': List.unmodifiable(_brands),
    };
  }

  @override
  Future<List<Product>> getProducts({bool forceRefresh = false}) async {
    await Future.delayed(const Duration(milliseconds: 50));
    return List.unmodifiable(_products);
  }

  @override
  Future<Product> addProduct(Product product) async {
    await Future.delayed(const Duration(milliseconds: 50));
    _products.insert(0, product);
    if (!_materials.contains(product.material)) _materials.add(product.material);
    if (!_brands.contains(product.brand)) _brands.add(product.brand);
    return product;
  }

  @override
  Future<Product> updateProduct(String id, Map<String, dynamic> updates) async {
    await Future.delayed(const Duration(milliseconds: 50));
    final index = _products.indexWhere((p) => p.id == id);
    if (index < 0) throw ApiException('Product not found ($id)');

    final old = _products[index];
    final updated = Product(
      id: old.id,
      name: updates['name'] as String? ?? old.name,
      material: updates['material'] as String? ?? old.material,
      brand: updates['brand'] as String? ?? old.brand,
      size: updates['size'] as String? ?? old.size,
      modelName: updates['model_name'] as String? ?? updates['modelName'] as String? ?? old.modelName,
      unit: updates['unit'] != null ? UnitType.fromString(updates['unit'].toString()) : old.unit,
      costPrice: (updates['cost_price'] ?? updates['costPrice'] ?? old.costPrice).toDouble(),
      sellingPrice: (updates['selling_price'] ?? updates['sellingPrice'] ?? old.sellingPrice).toDouble(),
      currentStock: (updates['current_stock'] ?? updates['currentStock'] ?? old.currentStock).toDouble(),
      minStockAlert: (updates['min_stock_alert'] ?? updates['minStockAlert'] ?? old.minStockAlert).toDouble(),
      isActive: updates['is_active'] ?? updates['isActive'] ?? old.isActive,
      version: (old.version ?? 1) + 1,
    );

    _products[index] = updated;
    return updated;
  }

  @override
  Future<List<LedgerEntry>> createTransaction(TransactionRequest request) async {
    await Future.delayed(const Duration(milliseconds: 100));
    final isSale = request.type.toUpperCase() == 'SALE';
    final eventId = 'evt_${DateTime.now().millisecondsSinceEpoch}';
    final List<LedgerEntry> createdEntries = [];
    final List<TransactionEventItem> eventItems = [];
    double eventTotal = 0.0;

    for (final item in request.items) {
      final index = _products.indexWhere((p) => p.id == item.productId);
      if (index >= 0) {
        final p = _products[index];
        final newStock = isSale
            ? (p.currentStock - item.quantity).clamp(0.0, double.infinity)
            : p.currentStock + item.quantity;
        _products[index] = p.copyWith(currentStock: newStock);

        final lineTotal = item.quantity * item.unitPrice;
        eventTotal += lineTotal;

        final entry = LedgerEntry(
          id: 'l_${DateTime.now().millisecondsSinceEpoch}',
          transactionId: eventId,
          productId: p.id,
          productName: p.name,
          type: isSale ? LedgerType.sale : LedgerType.purchase,
          quantity: item.quantity,
          unit: item.unit,
          unitPrice: item.unitPrice,
          amount: lineTotal,
          timestamp: DateTime.now(),
          note: request.partyName != null ? 'Party: ${request.partyName}' : request.note,
        );
        _ledger.insert(0, entry);
        createdEntries.add(entry);

        eventItems.add(TransactionEventItem(
          productId: p.id,
          productName: p.name,
          quantity: item.quantity,
          unit: item.unit,
          unitPrice: item.unitPrice,
          lineTotal: lineTotal,
        ));
      }
    }

    final now = DateTime.now();
    final dateStr = '${now.year}${now.month.toString().padLeft(2, "0")}${now.day.toString().padLeft(2, "0")}';
    final billNo = '$dateStr-${_transactionEvents.length + 1}';

    final event = TransactionEvent(
      id: eventId,
      billNumber: billNo,
      type: isSale ? LedgerType.sale : LedgerType.purchase,
      partyName: request.partyName,
      date: DateTime.now(),
      items: eventItems,
      totalAmount: eventTotal,
      note: request.note,
    );
    _transactionEvents.insert(0, event);

    return createdEntries;
  }

  @override
  Future<List<TransactionEvent>> getTransactionEvents({bool forceRefresh = false}) async {
    await Future.delayed(const Duration(milliseconds: 50));
    return List.unmodifiable(_transactionEvents);
  }

  @override
  Future<TransactionEvent> updateTransactionEvent(String id, Map<String, dynamic> updates) async {
    await Future.delayed(const Duration(milliseconds: 80));
    final index = _transactionEvents.indexWhere((e) => e.id == id);
    if (index < 0) throw ApiException('Transaction event not found ($id)');

    final old = _transactionEvents[index];

    // Revert previous stock movement for old items
    for (final item in old.items) {
      final pIndex = _products.indexWhere((p) => p.id == item.productId);
      if (pIndex >= 0) {
        final p = _products[pIndex];
        final revertedStock = old.type == LedgerType.sale
            ? p.currentStock + item.quantity
            : (p.currentStock - item.quantity).clamp(0.0, double.infinity);
        _products[pIndex] = p.copyWith(currentStock: revertedStock);
      }
    }

    List<TransactionEventItem> updatedItems = old.items;
    if (updates['items'] != null) {
      final List raw = updates['items'] as List;
      updatedItems = raw.map((i) => TransactionEventItem.fromJson(i as Map<String, dynamic>)).toList();
    }

    final newTotal = updatedItems.fold<double>(0.0, (sum, i) => sum + i.lineTotal);
    final partyName = updates['partyName'] as String? ?? updates['party_name'] as String? ?? old.partyName;
    final noteText = updates['notes'] as String? ?? updates['note'] as String? ?? old.note;
    final billNo = updates['referenceNo'] as String? ?? updates['billNumber'] as String? ?? updates['bill_number'] as String? ?? old.billNumber;

    // Apply updated stock movement for new items
    for (final item in updatedItems) {
      final pIndex = _products.indexWhere((p) => p.id == item.productId);
      if (pIndex >= 0) {
        final p = _products[pIndex];
        final newStock = old.type == LedgerType.sale
            ? (p.currentStock - item.quantity).clamp(0.0, double.infinity)
            : p.currentStock + item.quantity;
        _products[pIndex] = p.copyWith(currentStock: newStock);
      }
    }

    final updated = TransactionEvent(
      id: old.id,
      billNumber: billNo,
      type: old.type,
      partyName: partyName,
      date: old.date,
      items: updatedItems,
      totalAmount: newTotal,
      note: noteText,
    );

    _transactionEvents[index] = updated;

    // Synchronize corresponding ledger entries
    _ledger.removeWhere((l) => l.transactionId == id);
    for (final item in updatedItems) {
      _ledger.insert(
        0,
        LedgerEntry(
          id: 'l_sync_${DateTime.now().millisecondsSinceEpoch}_${item.productId}',
          transactionId: id,
          productId: item.productId,
          productName: item.productName,
          type: old.type,
          quantity: item.quantity,
          unit: item.unit,
          unitPrice: item.unitPrice,
          amount: item.lineTotal,
          timestamp: old.date,
          note: partyName != null ? 'Party: $partyName' : old.note,
        ),
      );
    }

    return updated;
  }

  @override
  Future<bool> deleteTransactionEvent(String id) async {
    await Future.delayed(const Duration(milliseconds: 80));
    final index = _transactionEvents.indexWhere((e) => e.id == id);
    if (index >= 0) {
      final event = _transactionEvents[index];

      for (final item in event.items) {
        final pIndex = _products.indexWhere((p) => p.id == item.productId);
        if (pIndex >= 0) {
          final p = _products[pIndex];
          double revertedStock = p.currentStock;
          if (event.type == LedgerType.sale) {
            revertedStock = p.currentStock + item.quantity;
          } else if (event.type == LedgerType.purchase) {
            revertedStock = (p.currentStock - item.quantity).clamp(0.0, double.infinity);
          } else if (event.type == LedgerType.adjustment) {
            revertedStock = (p.currentStock - item.quantity).clamp(0.0, double.infinity);
          }
          _products[pIndex] = p.copyWith(currentStock: revertedStock);
        }
      }

      _transactionEvents.removeAt(index);
      _ledger.removeWhere((l) => l.transactionId == id);
      return true;
    }
    return false;
  }

  @override
  Future<LedgerEntry> adjustStock(String productId, double delta, String reason) async {
    await Future.delayed(const Duration(milliseconds: 50));
    final index = _products.indexWhere((p) => p.id == productId);
    if (index < 0) throw ApiException('Product not found ($productId)');

    final p = _products[index];
    final newStock = (p.currentStock + delta).clamp(0.0, double.infinity);
    _products[index] = p.copyWith(currentStock: newStock);

    final eventId = 'evt_adj_${DateTime.now().millisecondsSinceEpoch}';

    final entry = LedgerEntry(
      id: 'l_adj_${DateTime.now().millisecondsSinceEpoch}',
      transactionId: eventId,
      productId: p.id,
      productName: p.name,
      type: LedgerType.adjustment,
      quantity: delta.abs(),
      unit: p.unit,
      unitPrice: p.sellingPrice,
      amount: delta.abs() * p.sellingPrice,
      timestamp: DateTime.now(),
      note: reason,
    );
    _ledger.insert(0, entry);

    final event = TransactionEvent(
      id: eventId,
      billNumber: 'ADJ-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      type: LedgerType.adjustment,
      partyName: null,
      date: DateTime.now(),
      note: reason,
      totalAmount: delta.abs() * p.sellingPrice,
      items: [
        TransactionEventItem(
          productId: p.id,
          productName: p.name,
          quantity: delta,
          unit: p.unit,
          unitPrice: p.sellingPrice,
          lineTotal: delta.abs() * p.sellingPrice,
        ),
      ],
    );
    _transactionEvents.insert(0, event);

    return entry;
  }

  @override
  Future<List<LedgerEntry>> getLedger({bool forceRefresh = false}) async {
    await Future.delayed(const Duration(milliseconds: 50));
    return List.unmodifiable(_ledger);
  }

  @override
  Stream<String> chatWithAgent(String message) async* {
    final lower = message.toLowerCase();
    await Future.delayed(const Duration(milliseconds: 200));

    if (lower.contains('profit') || lower.contains('sales') || lower.contains('today')) {
      final totalSales = _ledger
          .where((l) => l.type == LedgerType.sale)
          .fold<double>(0.0, (s, l) => s + l.amount);
      final estimatedProfit = totalSales * 0.22;
      final text = '📊 **Today\'s Business Summary**\n'
          '• **Total Sales**: ₹${totalSales.toStringAsFixed(0)}\n'
          '• **Estimated Margin (22%)**: ₹${estimatedProfit.toStringAsFixed(0)}\n'
          '• **Recent Orders**: ${_ledger.where((l) => l.type == LedgerType.sale).length} transactions completed.';
      for (final chunk in text.split(' ')) {
        yield '$chunk ';
        await Future.delayed(const Duration(milliseconds: 20));
      }
    } else if (lower.contains('low') || lower.contains('alert') || lower.contains('stock')) {
      final lowStockItems = _products.where((p) => p.isLowStock).toList();
      final text = '⚠️ **Low Stock Alert (${lowStockItems.length} items)**\n' +
          lowStockItems.map((p) => '• **${p.name}** (${p.brand}): ${p.formattedStock} remaining (Alert ≤ ${p.minStockAlert.toInt()})').join('\n');
      for (final chunk in text.split(' ')) {
        yield '$chunk ';
        await Future.delayed(const Duration(milliseconds: 20));
      }
    } else if (lower.contains('metal') || lower.contains('value') || lower.contains('valuation')) {
      final map = <String, double>{};
      for (final p in _products) {
        map[p.material] = (map[p.material] ?? 0) + p.stockValuation;
      }
      final totalVal = _products.fold<double>(0.0, (s, p) => s + p.stockValuation);
      final text = '💎 **Stock Valuation by Metal (Total: ₹${totalVal.toStringAsFixed(0)})**\n' +
          map.entries.map((e) => '• **${e.key}**: ₹${e.value.toStringAsFixed(0)} (${(e.value / totalVal * 100).toStringAsFixed(1)}%)').join('\n');
      for (final chunk in text.split(' ')) {
        yield '$chunk ';
        await Future.delayed(const Duration(milliseconds: 20));
      }
    } else {
      final text = '📦 **Top Utensil Inventory Status**\n'
          '• Total active catalog items: ${_products.length}\n'
          '• Low stock alerts pending: ${_products.where((p) => p.isLowStock).length}\n'
          '• Total inventory valuation: ₹${_products.fold<double>(0.0, (s, p) => s + p.stockValuation).toStringAsFixed(0)}';
      for (final chunk in text.split(' ')) {
        yield '$chunk ';
        await Future.delayed(const Duration(milliseconds: 20));
      }
    }
  }

  @override
  Future<AiChatResponse> askAi(String question, {String language = 'en'}) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final lower = question.toLowerCase();

    if (lower.contains('sales') || lower.contains('purchase') || lower.contains('summary')) {
      final totalSales = _ledger
          .where((l) => l.type == LedgerType.sale)
          .fold<double>(0.0, (s, l) => s + l.amount);
      final totalPurchases = _ledger
          .where((l) => l.type == LedgerType.purchase)
          .fold<double>(0.0, (s, l) => s + l.amount);

      return AiChatResponse(
        message: 'Retrieves total sales and total purchases grouped by transaction type.',
        chartType: 'BAR',
        chartTitle: 'Sales and Purchases Summary',
        xAxisKey: 'transaction_type',
        yAxisKeys: const ['total_amount'],
        data: [
          {'transaction_type': 'SALE', 'total_amount': totalSales > 0 ? totalSales : 3850.00},
          {'transaction_type': 'PURCHASE', 'total_amount': totalPurchases > 0 ? totalPurchases : 8500.00},
        ],
        executedSql: "SELECT type AS transaction_type, ROUND(SUM(total_amount), 2) AS total_amount FROM transactions WHERE type IN ('SALE', 'PURCHASE') GROUP BY type",
      );
    } else if (lower.contains('low') || lower.contains('alert') || lower.contains('stock')) {
      final lowStockItems = _products.where((p) => p.isLowStock).toList();
      return AiChatResponse(
        message: 'List of utensil products with current stock below alert threshold.',
        chartType: 'BAR',
        chartTitle: 'Low Stock Quantities',
        xAxisKey: 'product_name',
        yAxisKeys: const ['current_stock'],
        data: lowStockItems
            .map((p) => {'product_name': p.name, 'current_stock': p.currentStock})
            .toList(),
        executedSql: "SELECT name AS product_name, current_stock FROM products WHERE current_stock <= min_stock_alert",
      );
    } else if (lower.contains('metal') || lower.contains('value') || lower.contains('valuation')) {
      final map = <String, double>{};
      for (final p in _products) {
        map[p.material] = (map[p.material] ?? 0) + p.stockValuation;
      }
      return AiChatResponse(
        message: 'Breakdown of total inventory valuation by metal material.',
        chartType: 'PIE',
        chartTitle: 'Valuation by Metal Type',
        xAxisKey: 'material',
        yAxisKeys: const ['valuation'],
        data: map.entries
            .map((e) => {'material': e.key, 'valuation': e.value})
            .toList(),
        executedSql: "SELECT material, SUM(current_stock * cost_price) AS valuation FROM products GROUP BY material",
      );
    } else {
      final totalVal = _products.fold<double>(0.0, (s, p) => s + p.stockValuation);
      return AiChatResponse(
        message: 'Total catalog valuation across active utensil inventory.',
        chartType: 'KPI',
        chartTitle: 'Total Catalog Valuation',
        xAxisKey: 'total',
        yAxisKeys: const ['valuation'],
        data: [
          {'valuation': totalVal},
        ],
        executedSql: "SELECT ROUND(SUM(current_stock * cost_price), 2) AS valuation FROM products WHERE is_active = true",
      );
    }
  }
}

class ApiStoreRepository implements StoreRepository {
  final Dio dio;
  final Map<String, Future<dynamic>> _inFlightMutations = {};
  DateTime? _lastFetchedAt;

  DateTime? get lastFetchedAt => _lastFetchedAt;
  void clearLastFetchedAt() => _lastFetchedAt = null;

  ApiStoreRepository({
    String baseUrl = 'http://localhost:8080/api/v1',
    Dio? client,
  }) : dio = client ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 2),
              receiveTimeout: const Duration(seconds: 1),
              headers: {'Content-Type': 'application/json'},
            )) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final logMsg = '[API REQ] ${options.method} ${options.uri}';
          print(logMsg);
          developer.log(logMsg, name: 'API');
          if (options.data != null) {
            try {
              const encoder = JsonEncoder.withIndent('  ');
              final jsonText = encoder.convert(options.data);
              print(jsonText);
              developer.log(jsonText, name: 'API');
            } catch (_) {
              print(options.data.toString());
            }
          }
          return handler.next(options);
        },
        onResponse: (response, handler) {
          final logMsg = '[API RES] ${response.statusCode} ${response.requestOptions.uri}';
          print(logMsg);
          developer.log(logMsg, name: 'API');
          if (response.requestOptions.responseType != ResponseType.stream && response.data != null) {
            try {
              const encoder = JsonEncoder.withIndent('  ');
              final jsonText = encoder.convert(response.data);
              print(jsonText);
              developer.log(jsonText, name: 'API');
            } catch (_) {
              print(response.data.toString());
            }
          }
          return handler.next(response);
        },
        onError: (DioException e, handler) {
          String errorMsg = 'Backend connection failed';
          if (e.response != null) {
            final data = e.response?.data;
            if (data is Map<String, dynamic>) {
              if (data['message'] != null) {
                errorMsg = data['message'].toString();
              } else if (data['error'] != null) {
                errorMsg = data['error'].toString();
              } else if (data['errors'] != null) {
                errorMsg = data['errors'].toString();
              }
            } else if (data is String && data.isNotEmpty) {
              errorMsg = data;
            } else if (e.response?.statusMessage != null) {
              errorMsg = '${e.response?.statusCode}: ${e.response?.statusMessage}';
            }
          }
          final logMsg = '[API ERR] ${e.response?.statusCode} ${e.requestOptions.uri} -> $errorMsg';
          print(logMsg);
          developer.log(logMsg, name: 'API');
          return handler.reject(
            DioException(
              requestOptions: e.requestOptions,
              response: e.response,
              type: e.type,
              error: ApiException(errorMsg, statusCode: e.response?.statusCode),
            ),
          );
        },
      ),
    );

    // Initialize auto sync listener & periodic health check
    OfflineSyncEngine().initAutoSync(dio);
  }

  Future<T> _deduplicatedMutation<T>(
    String key,
    Future<T> Function(String idempotencyKey) action,
  ) async {
    if (_inFlightMutations.containsKey(key)) {
      debugPrint('[DEDUP] In-flight mutation already running for key $key. Returning active Future.');
      return await (_inFlightMutations[key] as Future<T>);
    }

    final idempotencyKey = const Uuid().v4();
    final future = action(idempotencyKey);
    _inFlightMutations[key] = future;

    try {
      return await future;
    } finally {
      _inFlightMutations.remove(key);
    }
  }

  bool _isNetworkOrServerDownError(dynamic e) {
    if (e is DioException) {
      final isTimeoutOrConn = e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError ||
          e.error is SocketException ||
          e.error is TimeoutException;
      final isServerDown = e.response != null &&
          (e.response!.statusCode == 502 || e.response!.statusCode == 503 || e.response!.statusCode == 504);
      return isTimeoutOrConn || isServerDown;
    }
    return e is SocketException || e is TimeoutException;
  }

  List<String> _parseStringList(dynamic raw) {
    if (raw == null || raw is! List) return [];
    final List<String> result = [];
    for (final item in raw) {
      if (item == null) continue;
      if (item is String) {
        if (item.trim().isNotEmpty) result.add(item.trim());
      } else if (item is Map) {
        final name = item['name'] ?? item['title'] ?? item['label'] ?? item['value'] ?? item['materialName'] ?? item['brandName'];
        if (name != null && name.toString().trim().isNotEmpty) {
          result.add(name.toString().trim());
        }
      } else {
        result.add(item.toString().trim());
      }
    }
    return result;
  }

  List _extractList(dynamic data) {
    if (data == null) return [];
    if (data is List) return data;
    if (data is Map && data.containsKey('data') && data['data'] is List) {
      return data['data'] as List;
    }
    return [];
  }

  Map<String, dynamic> _extractMap(dynamic data) {
    if (data is Map<String, dynamic>) {
      if (data.containsKey('data') && data['data'] is Map<String, dynamic>) {
        return data['data'] as Map<String, dynamic>;
      }
      return data;
    }
    return {};
  }

  @override
  Future<Map<String, List<String>>> getAttributes({bool forceRefresh = false}) async {
    final engine = OfflineSyncEngine();
    if (!forceRefresh && !engine.isOnline) {
      final cached = await engine.loadSnapshot('cached_attributes');
      if (cached.isNotEmpty) {
        return {
          'materials': _parseStringList(cached.first['materials']),
          'brands': _parseStringList(cached.first['brands']),
        };
      }
      return {'materials': [], 'brands': []};
    }

    try {
      final response = await dio.get('/attributes');
      engine.updateReachability(true, 'Online');
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final mapData = _extractMap(data);
        final res = {
          'materials': _parseStringList(mapData['materials'] ?? data['materials']),
          'brands': _parseStringList(mapData['brands'] ?? data['brands']),
        };
        await engine.saveSnapshot('cached_attributes', [
          {'materials': res['materials'], 'brands': res['brands']}
        ]);
        return res;
      }
    } catch (e) {
      final cached = await engine.loadSnapshot('cached_attributes');
      if (cached.isNotEmpty) {
        return {
          'materials': _parseStringList(cached.first['materials']),
          'brands': _parseStringList(cached.first['brands']),
        };
      }
    }
    return {'materials': [], 'brands': []};
  }

  @override
  Future<List<Product>> getProducts({bool forceRefresh = false}) async {
    final engine = OfflineSyncEngine();
    if (!forceRefresh && !engine.isOnline) {
      final cached = await engine.loadSnapshot('cached_products');
      if (cached.isNotEmpty) {
        return cached.map((json) => Product.fromJson(json)).toList();
      }
      return [];
    }

    try {
      final response = await dio.get('/products');
      engine.updateReachability(true, 'Online');
      _lastFetchedAt = DateTime.now();
      final List list = _extractList(response.data);
      final products = list.map((json) => Product.fromJson(json as Map<String, dynamic>)).toList();
      await engine.saveSnapshot('cached_products', products.map((p) => p.toJson()).toList());
      return products;
    } catch (e) {
      final cached = await engine.loadSnapshot('cached_products');
      if (cached.isNotEmpty) {
        return cached.map((json) => Product.fromJson(json)).toList();
      }
      if (_isNetworkOrServerDownError(e)) return [];
      rethrow;
    }
  }

  @override
  Future<Product> addProduct(Product product) {
    final key = 'POST:/products:${jsonEncode(product.toJson())}';
    return _deduplicatedMutation<Product>(key, (idempotencyKey) async {
      final engine = OfflineSyncEngine();
      try {
        final options = Options(
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 1),
          headers: {'X-Idempotency-Key': idempotencyKey},
        );
        final response = await dio.post('/products', data: product.toJson(), options: options);
        final map = _extractMap(response.data);
        final created = Product.fromJson(map.isNotEmpty ? map : (response.data as Map<String, dynamic>));

        final snapshot = await engine.loadSnapshot('cached_products');
        snapshot.insert(0, created.toJson());
        await engine.saveSnapshot('cached_products', snapshot);

        return created;
      } on DioException catch (e) {
        if (_isNetworkOrServerDownError(e)) {
          engine.updateReachability(false, 'Server unreachable');
          final tempId = 'local_${const Uuid().v4()}';
          final offlineProduct = product.copyWith(id: tempId);

          await engine.enqueueOperation(SyncOperation(
            opId: idempotencyKey,
            type: 'CREATE_PRODUCT',
            endpoint: '/products',
            method: 'POST',
            payload: offlineProduct.toJson(),
            tempId: tempId,
            createdAt: DateTime.now(),
          ));

          final snapshot = await engine.loadSnapshot('cached_products');
          snapshot.insert(0, offlineProduct.toJson());
          await engine.saveSnapshot('cached_products', snapshot);

          return offlineProduct;
        }
        if (e.error is ApiException) throw e.error!;
        rethrow;
      }
    });
  }

  @override
  Future<Product> updateProduct(String id, Map<String, dynamic> updates) {
    final key = 'PATCH:/products/$id:${jsonEncode(updates)}';
    return _deduplicatedMutation<Product>(key, (idempotencyKey) async {
      final engine = OfflineSyncEngine();
      try {
        final options = Options(
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 1),
          headers: {'X-Idempotency-Key': idempotencyKey},
        );
        final response = await dio.patch('/products/$id', data: updates, options: options);
        final map = _extractMap(response.data);
        final updated = Product.fromJson(map.isNotEmpty ? map : (response.data as Map<String, dynamic>));

        final snapshot = await engine.loadSnapshot('cached_products');
        final idx = snapshot.indexWhere((p) => p['id'] == id);
        if (idx >= 0) {
          snapshot[idx] = updated.toJson();
          await engine.saveSnapshot('cached_products', snapshot);
        }

        return updated;
      } on DioException catch (e) {
        if (_isNetworkOrServerDownError(e)) {
          engine.updateReachability(false, 'Server unreachable');
          await engine.enqueueOperation(SyncOperation(
            opId: idempotencyKey,
            type: 'UPDATE_PRODUCT',
            endpoint: '/products/$id',
            method: 'PATCH',
            payload: updates,
            createdAt: DateTime.now(),
          ));

          final snapshot = await engine.loadSnapshot('cached_products');
          final idx = snapshot.indexWhere((p) => p['id'] == id);
          if (idx >= 0) {
            final old = Product.fromJson(snapshot[idx]);
            final updated = old.copyWith(
              name: updates['name'] as String? ?? old.name,
              costPrice: (updates['costPrice'] ?? old.costPrice).toDouble(),
              sellingPrice: (updates['sellingPrice'] ?? old.sellingPrice).toDouble(),
              minStockAlert: (updates['minStockAlert'] ?? old.minStockAlert).toDouble(),
              isActive: updates['isActive'] ?? old.isActive,
            );
            snapshot[idx] = updated.toJson();
            await engine.saveSnapshot('cached_products', snapshot);
            return updated;
          }
        }
        if (e.error is ApiException) throw e.error!;
        rethrow;
      }
    });
  }

  @override
  Future<List<LedgerEntry>> createTransaction(TransactionRequest request) {
    final key = 'POST:/transactions:${jsonEncode(request.toJson())}';
    return _deduplicatedMutation<List<LedgerEntry>>(key, (idempotencyKey) async {
      final engine = OfflineSyncEngine();
      final resolvedIds = await engine.getResolvedIdsMap();
      final cachedProducts = await engine.loadSnapshot('cached_products');

      bool hasUnsyncedLocalProduct = false;
      final List<TransactionItemRequest> sanitizedItems = [];

      for (final item in request.items) {
        var pid = item.productId;
        if (pid.startsWith('local_')) {
          if (resolvedIds.containsKey(pid)) {
            pid = resolvedIds[pid]!;
          } else {
            final pMatch = cachedProducts.firstWhere(
              (p) => (p['id'] == pid || p['name'] == item.productName) && p['id'] != null && !(p['id'].toString().startsWith('local_')),
              orElse: () => {},
            );
            if (pMatch.isNotEmpty && pMatch['id'] != null) {
              pid = pMatch['id'].toString();
            } else {
              hasUnsyncedLocalProduct = true;
            }
          }
        }

        sanitizedItems.add(TransactionItemRequest(
          productId: pid,
          productName: item.productName,
          quantity: item.quantity,
          unit: item.unit,
          unitPrice: item.unitPrice,
        ));
      }

      final sanitizedRequest = TransactionRequest(
        type: request.type,
        items: sanitizedItems,
        partyName: request.partyName,
        note: request.note,
      );

      if (hasUnsyncedLocalProduct) {
        await engine.enqueueOperation(SyncOperation(
          opId: idempotencyKey,
          type: 'CREATE_TRANSACTION',
          endpoint: '/transactions',
          method: 'POST',
          payload: sanitizedRequest.toJson(),
          createdAt: DateTime.now(),
        ));

        // Optimistically apply stock movements to cached products
        final isSale = request.type.toUpperCase() == 'SALE';
        for (final item in sanitizedRequest.items) {
          final pIdx = cachedProducts.indexWhere((p) => p['id'] == item.productId);
          if (pIdx >= 0) {
            final p = Product.fromJson(cachedProducts[pIdx]);
            final newStock = isSale
                ? (p.currentStock - item.quantity).clamp(0.0, double.infinity)
                : p.currentStock + item.quantity;
            cachedProducts[pIdx] = p.copyWith(currentStock: newStock).toJson();
          }
        }
        await engine.saveSnapshot('cached_products', cachedProducts);

        return [];
      }

      try {
        final options = Options(
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 1),
          headers: {'X-Idempotency-Key': idempotencyKey},
        );
        final response = await dio.post('/transactions', data: sanitizedRequest.toJson(), options: options);
        final List list = _extractList(response.data);
        return list.map((json) => LedgerEntry.fromJson(json as Map<String, dynamic>)).toList();
      } on DioException catch (e) {
        if (_isNetworkOrServerDownError(e)) {
          engine.updateReachability(false, 'Server unreachable');
          await engine.enqueueOperation(SyncOperation(
            opId: idempotencyKey,
            type: 'CREATE_TRANSACTION',
            endpoint: '/transactions',
            method: 'POST',
            payload: sanitizedRequest.toJson(),
            createdAt: DateTime.now(),
          ));

          // Optimistically apply stock movements to cached products
          final isSale = request.type.toUpperCase() == 'SALE';
          for (final item in sanitizedRequest.items) {
            final pIdx = cachedProducts.indexWhere((p) => p['id'] == item.productId);
            if (pIdx >= 0) {
              final p = Product.fromJson(cachedProducts[pIdx]);
              final newStock = isSale
                  ? (p.currentStock - item.quantity).clamp(0.0, double.infinity)
                  : p.currentStock + item.quantity;
              cachedProducts[pIdx] = p.copyWith(currentStock: newStock).toJson();
            }
          }
          await engine.saveSnapshot('cached_products', cachedProducts);

          return [];
        }
        if (e.error is ApiException) throw e.error!;
        rethrow;
      }
    });
  }

  Future<List<TransactionEvent>> _getPendingOfflineTransactionEvents() async {
    final engine = OfflineSyncEngine();
    final queue = await engine.getQueue();
    final List<TransactionEvent> pendingEvents = [];

    for (final op in queue) {
      if (op.type == 'CREATE_TRANSACTION') {
        final payload = op.payload;
        final typeStr = (payload['type'] as String? ?? 'SALE').toUpperCase();
        final partyName = payload['partyName'] as String? ?? payload['party_name'] as String?;
        final note = payload['note'] as String? ?? payload['notes'] as String?;
        final List rawItems = payload['items'] as List? ?? [];

        final List<TransactionEventItem> items = [];
        double total = 0.0;

        for (final itemMap in rawItems) {
          if (itemMap is Map) {
            final m = Map<String, dynamic>.from(itemMap);
            final pName = m['productName'] as String? ?? m['product_name'] as String? ?? 'Utensil Item';
            final qty = (m['quantity'] as num? ?? 0.0).toDouble();
            final price = (m['unitPrice'] as num? ?? m['unit_price'] as num? ?? 0.0).toDouble();
            final unit = UnitType.fromString(m['unit']?.toString());
            final lineTotal = qty * price;
            total += lineTotal;

            items.add(TransactionEventItem(
              productId: m['productId']?.toString() ?? m['product_id']?.toString() ?? '',
              productName: pName,
              quantity: qty,
              unit: unit,
              unitPrice: price,
              lineTotal: lineTotal,
            ));
          }
        }

        final billNo = 'PENDING-${op.opId.length >= 6 ? op.opId.substring(0, 6).toUpperCase() : "SYNC"}';

        pendingEvents.add(TransactionEvent(
          id: op.opId,
          billNumber: billNo,
          type: typeStr == 'SALE' ? LedgerType.sale : LedgerType.purchase,
          partyName: partyName,
          date: op.createdAt,
          items: items,
          totalAmount: total,
          note: note != null ? '$note (Pending Sync)' : 'Pending Sync',
        ));
      } else if (op.type == 'ADJUST_STOCK') {
        final payload = op.payload;
        final productId = payload['productId']?.toString() ?? payload['product_id']?.toString() ?? '';
        final delta = (payload['delta'] as num? ?? 0.0).toDouble();
        final reason = payload['reason'] as String? ?? 'Adjustment';

        pendingEvents.add(TransactionEvent(
          id: op.opId,
          billNumber: 'ADJ-${op.opId.length >= 6 ? op.opId.substring(0, 6).toUpperCase() : "SYNC"}',
          type: LedgerType.adjustment,
          partyName: null,
          date: op.createdAt,
          items: [
            TransactionEventItem(
              productId: productId,
              productName: 'Inventory Item',
              quantity: delta,
              unit: UnitType.pcs,
              unitPrice: 0.0,
              lineTotal: 0.0,
            ),
          ],
          totalAmount: 0.0,
          note: '$reason (Pending Sync)',
        ));
      }
    }

    return pendingEvents;
  }

  @override
  Future<List<TransactionEvent>> getTransactionEvents({bool forceRefresh = false}) async {
    final engine = OfflineSyncEngine();
    final pendingEvents = await _getPendingOfflineTransactionEvents();
    if (!forceRefresh && !engine.isOnline) {
      final cached = await engine.loadSnapshot('cached_transactions');
      final List<TransactionEvent> events = cached.isNotEmpty
          ? cached.map((json) => TransactionEvent.fromJson(json)).toList()
          : [];
      return [...pendingEvents, ...events];
    }

    try {
      final response = await dio.get('/transactions');
      engine.updateReachability(true, 'Online');
      _lastFetchedAt = DateTime.now();
      final List list = _extractList(response.data);
      final events = list.map((json) => TransactionEvent.fromJson(json as Map<String, dynamic>)).toList();
      await engine.saveSnapshot('cached_transactions', events.map((e) => e.toJson()).toList());
      return [...pendingEvents, ...events];
    } catch (e) {
      final cached = await engine.loadSnapshot('cached_transactions');
      final List<TransactionEvent> events = cached.isNotEmpty
          ? cached.map((json) => TransactionEvent.fromJson(json)).toList()
          : [];
      return [...pendingEvents, ...events];
    }
  }

  @override
  Future<TransactionEvent> updateTransactionEvent(String id, Map<String, dynamic> updates) {
    final key = 'PATCH:/transactions/$id:${jsonEncode(updates)}';
    return _deduplicatedMutation<TransactionEvent>(key, (idempotencyKey) async {
      final engine = OfflineSyncEngine();
      try {
        final payload = <String, dynamic>{};
        if (updates.containsKey('partyName')) payload['partyName'] = updates['partyName'];
        if (updates.containsKey('notes')) payload['notes'] = updates['notes'];

        final options = Options(
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 1),
          headers: {'X-Idempotency-Key': idempotencyKey},
        );
        final response = await dio.patch('/transactions/$id', data: payload.isNotEmpty ? payload : updates, options: options);
        final map = _extractMap(response.data);
        return TransactionEvent.fromJson(map.isNotEmpty ? map : (response.data as Map<String, dynamic>));
      } on DioException catch (e) {
        if (_isNetworkOrServerDownError(e)) {
          engine.updateReachability(false, 'Server unreachable');
          await engine.enqueueOperation(SyncOperation(
            opId: idempotencyKey,
            type: 'UPDATE_TRANSACTION',
            endpoint: '/transactions/$id',
            method: 'PATCH',
            payload: updates,
            createdAt: DateTime.now(),
          ));
        }
        if (e.error is ApiException) throw e.error!;
        rethrow;
      }
    });
  }

  @override
  Future<bool> deleteTransactionEvent(String id) async {
    final engine = OfflineSyncEngine();
    final queue = await engine.getQueue();
    final pendingOpIdx = queue.indexWhere((o) => o.opId == id);

    // Case A: Deleting an un-synced offline event before it reached the server
    if (pendingOpIdx >= 0) {
      final op = queue[pendingOpIdx];
      await engine.discardOperation(id);

      // Reverse optimistic stock change in cached_products
      if (op.type == 'CREATE_TRANSACTION') {
        final payload = op.payload;
        final isSale = (payload['type'] as String? ?? 'SALE').toUpperCase() == 'SALE';
        final List rawItems = payload['items'] as List? ?? [];
        final cachedProducts = await engine.loadSnapshot('cached_products');

        for (final itemMap in rawItems) {
          if (itemMap is Map) {
            final pId = itemMap['productId']?.toString() ?? itemMap['product_id']?.toString();
            final qty = (itemMap['quantity'] as num? ?? 0.0).toDouble();
            final pIdx = cachedProducts.indexWhere((p) => p['id'] == pId);
            if (pIdx >= 0) {
              final p = Product.fromJson(cachedProducts[pIdx]);
              final revertedStock = isSale
                  ? p.currentStock + qty
                  : (p.currentStock - qty).clamp(0.0, double.infinity);
              cachedProducts[pIdx] = p.copyWith(currentStock: revertedStock).toJson();
            }
          }
        }
        await engine.saveSnapshot('cached_products', cachedProducts);
      } else if (op.type == 'ADJUST_STOCK') {
        final payload = op.payload;
        final pId = payload['productId']?.toString() ?? payload['product_id']?.toString();
        final delta = (payload['delta'] as num? ?? 0.0).toDouble();
        final cachedProducts = await engine.loadSnapshot('cached_products');
        final pIdx = cachedProducts.indexWhere((p) => p['id'] == pId);
        if (pIdx >= 0) {
          final p = Product.fromJson(cachedProducts[pIdx]);
          final revertedStock = (p.currentStock - delta).clamp(0.0, double.infinity);
          cachedProducts[pIdx] = p.copyWith(currentStock: revertedStock).toJson();
          await engine.saveSnapshot('cached_products', cachedProducts);
        }
      }

      return true;
    }

    // Case B: Deleting a synced server event (or sending HTTP DELETE)
    final key = 'DELETE:/transactions/$id';
    return _deduplicatedMutation<bool>(key, (idempotencyKey) async {
      try {
        final options = Options(
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 1),
          headers: {'X-Idempotency-Key': idempotencyKey},
        );
        final response = await dio.delete('/transactions/$id', options: options);
        return response.statusCode == 200 || response.statusCode == 204;
      } on DioException catch (e) {
        if (_isNetworkOrServerDownError(e)) {
          engine.updateReachability(false, 'Server unreachable');
          await engine.enqueueOperation(SyncOperation(
            opId: idempotencyKey,
            type: 'DELETE_TRANSACTION',
            endpoint: '/transactions/$id',
            method: 'DELETE',
            payload: {'transactionId': id},
            createdAt: DateTime.now(),
          ));

          // Remove event from cached_transactions
          final cachedTransactions = await engine.loadSnapshot('cached_transactions');
          final targetIdx = cachedTransactions.indexWhere((t) => t['id'] == id || t['billNumber'] == id);
          if (targetIdx >= 0) {
            final targetEvent = TransactionEvent.fromJson(cachedTransactions[targetIdx]);
            cachedTransactions.removeAt(targetIdx);
            await engine.saveSnapshot('cached_transactions', cachedTransactions);

            // Revert stock impact in cached_products
            final cachedProducts = await engine.loadSnapshot('cached_products');
            for (final item in targetEvent.items) {
              final pIdx = cachedProducts.indexWhere((p) => p['id'] == item.productId);
              if (pIdx >= 0) {
                final p = Product.fromJson(cachedProducts[pIdx]);
                double revertedStock = p.currentStock;
                if (targetEvent.type == LedgerType.sale) {
                  revertedStock = p.currentStock + item.quantity;
                } else if (targetEvent.type == LedgerType.purchase) {
                  revertedStock = (p.currentStock - item.quantity).clamp(0.0, double.infinity);
                } else if (targetEvent.type == LedgerType.adjustment) {
                  revertedStock = (p.currentStock - item.quantity).clamp(0.0, double.infinity);
                }
                cachedProducts[pIdx] = p.copyWith(currentStock: revertedStock).toJson();
              }
            }
            await engine.saveSnapshot('cached_products', cachedProducts);
          }

          return true;
        }
        if (e.error is ApiException) throw e.error!;
        rethrow;
      }
    });
  }

  @override
  Future<LedgerEntry> adjustStock(String productId, double delta, String reason) {
    final payload = {
      'productId': productId,
      'product_id': productId,
      'delta': delta,
      'reason': reason,
    };
    final key = 'POST:/stock/adjust:${jsonEncode(payload)}';

    return _deduplicatedMutation<LedgerEntry>(key, (idempotencyKey) async {
      final engine = OfflineSyncEngine();
      try {
        final options = Options(
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 1),
          headers: {'X-Idempotency-Key': idempotencyKey},
        );
        final response = await dio.post('/stock/adjust', data: payload, options: options);
        final map = _extractMap(response.data);
        return LedgerEntry.fromJson(map.isNotEmpty ? map : (response.data as Map<String, dynamic>));
      } on DioException catch (e) {
        if (_isNetworkOrServerDownError(e)) {
          engine.updateReachability(false, 'Server unreachable');
          await engine.enqueueOperation(SyncOperation(
            opId: idempotencyKey,
            type: 'ADJUST_STOCK',
            endpoint: '/stock/adjust',
            method: 'POST',
            payload: payload,
            createdAt: DateTime.now(),
          ));

          // Optimistically update stock in cached_products snapshot
          final cachedProducts = await engine.loadSnapshot('cached_products');
          final pIdx = cachedProducts.indexWhere((p) => p['id'] == productId);
          if (pIdx >= 0) {
            final p = Product.fromJson(cachedProducts[pIdx]);
            final newStock = (p.currentStock + delta).clamp(0.0, double.infinity);
            cachedProducts[pIdx] = p.copyWith(currentStock: newStock).toJson();
            await engine.saveSnapshot('cached_products', cachedProducts);
          }

          return LedgerEntry(
            id: 'l_offline_${DateTime.now().millisecondsSinceEpoch}',
            productId: productId,
            productName: 'Item',
            type: LedgerType.adjustment,
            quantity: delta.abs(),
            unit: UnitType.pcs,
            unitPrice: 0.0,
            amount: 0.0,
            timestamp: DateTime.now(),
            note: reason,
          );
        }
        if (e.error is ApiException) throw e.error!;
        rethrow;
      }
    });
  }

  @override
  Future<List<LedgerEntry>> getLedger({bool forceRefresh = false}) async {
    final engine = OfflineSyncEngine();
    if (!forceRefresh && !engine.isOnline) {
      final cached = await engine.loadSnapshot('cached_ledger');
      if (cached.isNotEmpty) {
        return cached.map((json) => LedgerEntry.fromJson(json)).toList();
      }
      return [];
    }

    try {
      final response = await dio.get('/stock/ledger');
      engine.updateReachability(true, 'Online');
      final List list = _extractList(response.data);
      final entries = list.map((json) => LedgerEntry.fromJson(json as Map<String, dynamic>)).toList();
      await engine.saveSnapshot('cached_ledger', entries.map((e) => e.toJson()).toList());
      return entries;
    } catch (e) {
      final cached = await engine.loadSnapshot('cached_ledger');
      if (cached.isNotEmpty) {
        return cached.map((json) => LedgerEntry.fromJson(json)).toList();
      }
      return [];
    }
  }

  @override
  Stream<String> chatWithAgent(String message) async* {
    final engine = OfflineSyncEngine();
    final online = await engine.checkOnline();
    if (!online) {
      yield '🤖 **Offline Mode Notice**\n'
          'AI Assistant requires an active internet connection. Your local inventory, transactions, and stock adjustments continue working offline.';
      return;
    }

    try {
      final response = await dio.post(
        '/ai/ask',
        data: {'question': message},
        options: Options(
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );

      final dynamic data = response.data;
      String? answer;

      if (data is Map) {
        final mapData = (data.containsKey('data') && data['data'] is Map)
            ? Map<String, dynamic>.from(data['data'] as Map)
            : Map<String, dynamic>.from(data);
        answer = mapData['answer']?.toString() ?? mapData['response']?.toString() ?? mapData['message']?.toString() ?? mapData['text']?.toString();
      } else if (data is String) {
        try {
          final parsed = jsonDecode(data);
          if (parsed is Map) {
            answer = parsed['answer']?.toString() ?? parsed['response']?.toString() ?? parsed['message']?.toString() ?? parsed['text']?.toString();
          } else {
            answer = data;
          }
        } catch (_) {
          answer = data;
        }
      }

      if (answer != null && answer.trim().isNotEmpty) {
        final words = answer.trim().split(' ');
        for (final word in words) {
          yield '$word ';
          await Future.delayed(const Duration(milliseconds: 15));
        }
      } else {
        yield 'No response answer returned from AI Assistant.';
      }
    } on DioException catch (e) {
      if (_isNetworkOrServerDownError(e)) {
        yield '🤖 **Offline Mode Notice**\n'
            'AI Assistant requires an active internet connection. Your local inventory and transactions continue working offline.';
      } else {
        var msg = e.message ?? 'AI Assistant request failed';
        if (e.response?.data is Map && e.response?.data['message'] != null) {
          msg = e.response?.data['message'].toString() ?? msg;
        } else if (e.response?.data is Map && e.response?.data['error'] != null) {
          msg = e.response?.data['error'].toString() ?? msg;
        }
        yield '⚠️ **Error**: $msg';
      }
    } catch (e) {
      yield '⚠️ **Error**: $e';
    }
  }

  @override
  Future<AiChatResponse> askAi(String question, {String language = 'en'}) async {
    final engine = OfflineSyncEngine();
    final online = await engine.checkOnline();
    if (!online) {
      throw ApiException('Offline Mode: AI Analytics requires an active internet connection.');
    }

    try {
      final response = await dio.post(
        '/ai/ask',
        data: {
          'question': question.trim(),
          'language': language,
        },
        options: Options(
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );

      engine.updateReachability(true, 'Online');

      final dynamic data = response.data;
      if (data is Map<String, dynamic>) {
        return AiChatResponse.fromJson(data);
      } else if (data is String) {
        final parsed = jsonDecode(data);
        if (parsed is Map<String, dynamic>) {
          return AiChatResponse.fromJson(parsed);
        }
      }
      throw ApiException('Invalid AI response format.');
    } on DioException catch (e) {
      if (_isNetworkOrServerDownError(e)) {
        engine.updateReachability(false, 'Server unreachable');
        throw ApiException('AI Service unreachable. Please check backend connection.');
      }
      var msg = e.message ?? 'AI Assistant query failed';
      if (e.response?.data is Map && e.response?.data['message'] != null) {
        msg = e.response?.data['message'].toString() ?? msg;
      } else if (e.response?.data is Map && e.response?.data['error'] != null) {
        msg = e.response?.data['error'].toString() ?? msg;
      }
      throw ApiException(msg);
    } catch (e) {
      throw ApiException('AI Assistant Error: $e');
    }
  }
}
