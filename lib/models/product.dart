double _parseDouble(dynamic val) {
  if (val == null) return 0.0;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString()) ?? 0.0;
}

String formatQty(double qty) {
  final str = qty.toStringAsFixed(3);
  return str.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
}

enum UnitType {
  pcs,
  pkt,
  kg;

  String get label {
    switch (this) {
      case UnitType.pcs:
        return 'Pcs';
      case UnitType.pkt:
        return 'Pkt';
      case UnitType.kg:
        return 'kg';
    }
  }

  String formatQuantity(double qty) {
    final formatted = formatQty(qty);
    if (this == UnitType.kg) {
      return '$formatted kg';
    } else {
      return '$formatted $label';
    }
  }

  static UnitType fromString(String? value) {
    if (value == null) return UnitType.pcs;
    final val = value.trim().toLowerCase();
    if (val == 'kg' || val == 'kilogram') return UnitType.kg;
    if (val == 'pkt' || val == 'packet') return UnitType.pkt;
    return UnitType.pcs;
  }
}

class Product {
  final String id;
  final String name;
  final String material;
  final String brand;
  final String size;
  final String? modelName;
  final UnitType unit;
  final double costPrice;
  final double sellingPrice;
  final double currentStock;
  final double minStockAlert;
  final bool isActive;
  final int? version;

  const Product({
    required this.id,
    required this.name,
    required this.material,
    required this.brand,
    required this.size,
    this.modelName,
    required this.unit,
    required this.costPrice,
    required this.sellingPrice,
    required this.currentStock,
    required this.minStockAlert,
    this.isActive = true,
    this.version,
  });

  bool get isLowStock => isActive && currentStock <= minStockAlert;

  double get stockValuation => currentStock * costPrice;
  double get sellingValuation => currentStock * sellingPrice;

  String get formattedStock => unit.formatQuantity(currentStock);

  String get sku {
    final matCode = _shortCode(material, fallback: 'UT');
    final nameCode = _shortCode(name, fallback: 'ITEM');
    final brandCode = _shortCode(brand, fallback: 'LOCAL');
    final sizeCode = size.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    return '$matCode-$nameCode-$brandCode-$sizeCode';
  }

  static String _shortCode(String text, {required String fallback}) {
    final clean = text.replaceAll(RegExp(r'[^a-zA-Z0-9 ]'), '').trim();
    if (clean.isEmpty) return fallback;
    final words = clean.split(RegExp(r'\s+'));
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    return clean.length >= 3 ? clean.substring(0, 3).toUpperCase() : clean.toUpperCase();
  }

  Product copyWith({
    String? id,
    String? name,
    String? material,
    String? brand,
    String? size,
    String? modelName,
    UnitType? unit,
    double? costPrice,
    double? sellingPrice,
    double? currentStock,
    double? minStockAlert,
    bool? isActive,
    int? version,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      material: material ?? this.material,
      brand: brand ?? this.brand,
      size: size ?? this.size,
      modelName: modelName ?? this.modelName,
      unit: unit ?? this.unit,
      costPrice: costPrice ?? this.costPrice,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      currentStock: currentStock ?? this.currentStock,
      minStockAlert: minStockAlert ?? this.minStockAlert,
      isActive: isActive ?? this.isActive,
      version: version ?? this.version,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'modelName': modelName,
        'materialName': material,
        'brandName': brand,
        'sizeLabel': size,
        'unitType': unit.name.toUpperCase(),
        'costPrice': costPrice,
        'sellingPrice': sellingPrice,
        'openingStock': currentStock,
        'minStockAlert': minStockAlert,
        'isActive': isActive,
        'sku': sku,
        if (version != null) 'version': version,
      };

  factory Product.fromJson(Map<String, dynamic> json) {
    String extractName(dynamic val, String fallback) {
      if (val == null) return fallback;
      if (val is String) return val.trim().isEmpty ? fallback : val.trim();
      if (val is Map) return val['name']?.toString() ?? val['title']?.toString() ?? fallback;
      return val.toString();
    }

    return Product(
      id: json['id']?.toString() ?? 'p_${DateTime.now().millisecondsSinceEpoch}',
      name: json['name']?.toString() ?? json['product_name']?.toString() ?? 'Utensil',
      material: extractName(json['materialName'] ?? json['material_name'] ?? json['material'], 'Stainless Steel'),
      brand: extractName(json['brandName'] ?? json['brand_name'] ?? json['brand'], 'Local / Unbranded'),
      size: json['sizeLabel']?.toString() ?? json['size_label']?.toString() ?? json['size']?.toString() ?? 'Std',
      modelName: json['modelName']?.toString() ?? json['model_name']?.toString(),
      unit: UnitType.fromString((json['unitType'] ?? json['unit_type'] ?? json['unit'])?.toString()),
      costPrice: _parseDouble(json['costPrice'] ?? json['cost_price']),
      sellingPrice: _parseDouble(json['sellingPrice'] ?? json['selling_price']),
      currentStock: _parseDouble(json['currentStock'] ?? json['current_stock'] ?? json['openingStock'] ?? json['opening_stock']),
      minStockAlert: _parseDouble(json['minStockAlert'] ?? json['min_stock_alert'] ?? 5.0),
      isActive: (json['isActive'] ?? json['is_active']) as bool? ?? true,
      version: int.tryParse(json['version']?.toString() ?? '0') ?? 0,
    );
  }
}

enum LedgerType {
  sale,
  purchase,
  adjustment;

  String get label {
    switch (this) {
      case LedgerType.sale:
        return 'SALE';
      case LedgerType.purchase:
        return 'PURCHASE';
      case LedgerType.adjustment:
        return 'ADJUST';
    }
  }

  static LedgerType fromString(String? val) {
    if (val == null) return LedgerType.adjustment;
    final clean = val.trim().toLowerCase();
    if (clean == 'sale' || clean == 'out') return LedgerType.sale;
    if (clean == 'purchase' || clean == 'in') return LedgerType.purchase;
    return LedgerType.adjustment;
  }
}

class LedgerEntry {
  final String id;
  final String? transactionId;
  final String productId;
  final String productName;
  final LedgerType type;
  final double quantity;
  final UnitType unit;
  final double unitPrice;
  final double amount;
  final DateTime timestamp;
  final String? note;

  const LedgerEntry({
    required this.id,
    this.transactionId,
    required this.productId,
    required this.productName,
    required this.type,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    required this.amount,
    required this.timestamp,
    this.note,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'transactionId': transactionId,
        'productId': productId,
        'productName': productName,
        'type': type.name.toUpperCase(),
        'quantity': quantity,
        'unitType': unit.name.toUpperCase(),
        'unitPrice': unitPrice,
        'amount': amount,
        'timestamp': timestamp.toIso8601String(),
        'note': note,
      };

  factory LedgerEntry.fromJson(Map<String, dynamic> json) {
    final rawDate = json['timestamp'] ?? json['createdAt'] ?? json['created_at'] ?? json['date'];
    DateTime d;
    if (rawDate is String && rawDate.trim().isNotEmpty) {
      d = DateTime.tryParse(rawDate.trim())?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0);
    } else if (rawDate is int) {
      d = DateTime.fromMillisecondsSinceEpoch(rawDate).toLocal();
    } else {
      d = DateTime.fromMillisecondsSinceEpoch(0);
    }

    return LedgerEntry(
      id: json['id'] as String? ?? 'l_${DateTime.now().millisecondsSinceEpoch}',
      transactionId: json['transaction_id'] as String? ?? json['transactionId'] as String?,
      productId: json['product_id'] as String? ?? json['productId'] as String? ?? '',
      productName: json['product_name'] as String? ?? json['productName'] as String? ?? 'Item',
      type: LedgerType.fromString(json['type'] as String?),
      quantity: _parseDouble(json['quantity'] ?? 1.0),
      unit: UnitType.fromString((json['unitType'] ?? json['unit_type'] ?? json['unit'])?.toString()),
      unitPrice: _parseDouble(json['unit_price'] ?? json['unitPrice']),
      amount: _parseDouble(json['amount']),
      timestamp: d,
      note: json['note'] as String?,
    );
  }
}

class TransactionEventItem {
  final String productId;
  final String productName;
  final double quantity;
  final UnitType unit;
  final double unitPrice;
  final double lineTotal;

  const TransactionEventItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    required this.lineTotal,
  });

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'productName': productName,
        'quantity': quantity,
        'unitType': unit.name.toUpperCase(),
        'unitPrice': unitPrice,
        'lineTotal': lineTotal,
      };

  factory TransactionEventItem.fromJson(Map<String, dynamic> json) {
    final qty = _parseDouble(json['quantity'] ?? 1.0);
    final price = _parseDouble(json['unit_price'] ?? json['unitPrice']);
    return TransactionEventItem(
      productId: json['product_id'] as String? ?? json['productId'] as String? ?? '',
      productName: json['product_name'] as String? ?? json['productName'] as String? ?? 'Item',
      quantity: qty,
      unit: UnitType.fromString((json['unitType'] ?? json['unit_type'] ?? json['unit'])?.toString()),
      unitPrice: price,
      lineTotal: _parseDouble(json['line_total'] ?? json['lineTotal'] ?? (qty * price)),
    );
  }
}

class TransactionEvent {
  final String id;
  final String billNumber;
  final LedgerType type;
  final String? partyName;
  final DateTime date;
  final List<TransactionEventItem> items;
  final double totalAmount;
  final String? note;

  const TransactionEvent({
    required this.id,
    required this.billNumber,
    required this.type,
    this.partyName,
    required this.date,
    required this.items,
    required this.totalAmount,
    this.note,
  });

  String get summaryText {
    if (items.isEmpty) return 'No items';
    if (items.length == 1) {
      final first = items.first;
      return '${first.unit.formatQuantity(first.quantity)} ${first.productName}';
    }
    return '${items.length} Items (${items.first.productName}...)';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'billNumber': billNumber,
        'type': type.name.toUpperCase(),
        'partyName': partyName,
        'date': date.toIso8601String(),
        'items': items.map((i) => i.toJson()).toList(),
        'totalAmount': totalAmount,
        'notes': note,
      };

  factory TransactionEvent.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?) ?? [];

    final rawDate = json['date'] ??
        json['createdAt'] ??
        json['created_at'] ??
        json['timestamp'] ??
        json['transactionDate'] ??
        json['transaction_date'];

    DateTime d;
    if (rawDate is String && rawDate.trim().isNotEmpty) {
      d = DateTime.tryParse(rawDate.trim())?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0);
    } else if (rawDate is int) {
      d = DateTime.fromMillisecondsSinceEpoch(rawDate).toLocal();
    } else {
      d = DateTime.fromMillisecondsSinceEpoch(0);
    }

    final dateSeq = '${d.year}${d.month.toString().padLeft(2, "0")}${d.day.toString().padLeft(2, "0")}-1';
    final refNo = (json['referenceNo'] ?? json['reference_no'] ?? json['billNumber'] ?? json['bill_number'])?.toString();

    return TransactionEvent(
      id: json['id'] as String? ?? 'evt_${DateTime.now().millisecondsSinceEpoch}',
      billNumber: (refNo != null && refNo.trim().isNotEmpty) ? refNo.trim() : dateSeq,
      type: LedgerType.fromString(json['type'] as String?),
      partyName: json['party_name'] as String? ?? json['partyName'] as String?,
      date: d,
      items: rawItems.map((i) => TransactionEventItem.fromJson(i as Map<String, dynamic>)).toList(),
      totalAmount: _parseDouble(json['total_amount'] ?? json['totalAmount']),
      note: json['note'] as String? ?? json['notes'] as String? ?? json['reason'] as String?,
    );
  }
}

class TransactionItemRequest {
  final String productId;
  final String productName;
  final double quantity;
  final UnitType unit;
  final double unitPrice;

  const TransactionItemRequest({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
  });

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'quantity': quantity,
        'unitPrice': unitPrice,
      };
}

class TransactionRequest {
  final String type; // "SALE" or "PURCHASE"
  final List<TransactionItemRequest> items;
  final String? partyName;
  final String? note;

  const TransactionRequest({
    required this.type,
    required this.items,
    this.partyName,
    this.note,
  });

  Map<String, dynamic> toJson() => {
        'type': type.toUpperCase(),
        'partyName': partyName,
        'notes': note,
        'items': items.map((e) => e.toJson()).toList(),
      };
}
