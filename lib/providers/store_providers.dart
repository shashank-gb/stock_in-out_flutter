import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/product.dart';
import '../repositories/store_repository.dart';
import '../services/offline_sync_service.dart';

/// CODE-ONLY CONFIGURATION FLAGS:
/// Flip these boolean flags in code during testing/development.
final useMockDataProvider = StateProvider<bool>((ref) => false);
final emptyMockDataProvider = StateProvider<bool>((ref) => false);
final apiBaseUrlProvider = StateProvider<String>((ref) => 'https://stock-in-out-okgz.onrender.com/api/v1');
// final apiBaseUrlProvider = StateProvider<String>((ref) => 'http://192.168.1.34:8080/api/v1');

final repositoryProvider = Provider<StoreRepository>((ref) {
  final useMock = ref.watch(useMockDataProvider);
  final emptyMock = ref.watch(emptyMockDataProvider);
  final baseUrl = ref.watch(apiBaseUrlProvider);

  if (emptyMock) {
    return MockStoreRepository(isEmpty: true);
  } else if (useMock) {
    return MockStoreRepository(isEmpty: false);
  } else {
    return ApiStoreRepository(baseUrl: baseUrl);
  }
});

class InventoryFilterState {
  final String searchQuery;
  final String selectedMaterial;
  final bool showOnlyLowStock;
  final bool showInactive;

  const InventoryFilterState({
    this.searchQuery = '',
    this.selectedMaterial = 'All',
    this.showOnlyLowStock = false,
    this.showInactive = false,
  });

  InventoryFilterState copyWith({
    String? searchQuery,
    String? selectedMaterial,
    bool? showOnlyLowStock,
    bool? showInactive,
  }) {
    return InventoryFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedMaterial: selectedMaterial ?? this.selectedMaterial,
      showOnlyLowStock: showOnlyLowStock ?? this.showOnlyLowStock,
      showInactive: showInactive ?? this.showInactive,
    );
  }
}

class InventoryFilterNotifier extends StateNotifier<InventoryFilterState> {
  InventoryFilterNotifier() : super(const InventoryFilterState());

  void setSearchQuery(String q) => state = state.copyWith(searchQuery: q);
  void setSelectedMaterial(String mat) => state = state.copyWith(selectedMaterial: mat);
  void toggleLowStockFilter() => state = state.copyWith(showOnlyLowStock: !state.showOnlyLowStock);
  void setShowOnlyLowStock(bool val) => state = state.copyWith(showOnlyLowStock: val);
  void toggleInactiveFilter() => state = state.copyWith(showInactive: !state.showInactive);
  void resetFilters() => state = const InventoryFilterState();
}

final inventoryFilterProvider =
    StateNotifierProvider<InventoryFilterNotifier, InventoryFilterState>((ref) {
  return InventoryFilterNotifier();
});

class ProductsNotifier extends StateNotifier<AsyncValue<List<Product>>> {
  final StoreRepository _repo;

  ProductsNotifier(this._repo) : super(const AsyncValue.loading()) {
    loadProducts();
  }

  Future<void> loadProducts({bool forceRefresh = false}) async {
    if (state is! AsyncData) {
      state = const AsyncValue.loading();
    }
    try {
      final list = await _repo.getProducts(forceRefresh: forceRefresh);
      state = AsyncValue.data(list);
    } catch (e, st) {
      if (state is AsyncData && (state.value?.isNotEmpty ?? false)) {
        // Keep existing cached data on background error
      } else {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<void> addProduct(Product product) async {
    await _repo.addProduct(product);
    await loadProducts();
  }

  Future<void> updateProduct(String id, Map<String, dynamic> updates) async {
    await _repo.updateProduct(id, updates);
    await loadProducts();
  }

  Future<void> adjustStock(String productId, double delta, String reason) async {
    await _repo.adjustStock(productId, delta, reason);
    await loadProducts();
  }

  Future<void> executeTransaction(TransactionRequest request) async {
    await _repo.createTransaction(request);
    await loadProducts();
  }
}

final productsNotifierProvider =
    StateNotifierProvider<ProductsNotifier, AsyncValue<List<Product>>>((ref) {
  final repo = ref.watch(repositoryProvider);
  return ProductsNotifier(repo);
});

class EventsNotifier extends StateNotifier<AsyncValue<List<TransactionEvent>>> {
  final StoreRepository _repo;

  EventsNotifier(this._repo) : super(const AsyncValue.loading()) {
    loadEvents();
  }

  Future<void> loadEvents({bool forceRefresh = false}) async {
    if (state is! AsyncData) {
      state = const AsyncValue.loading();
    }
    try {
      final list = await _repo.getTransactionEvents(forceRefresh: forceRefresh);
      state = AsyncValue.data(list);
    } catch (e, st) {
      if (state is AsyncData && (state.value?.isNotEmpty ?? false)) {
        // Keep existing cached data on background error
      } else {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<void> updateEvent(String id, Map<String, dynamic> updates) async {
    try {
      await _repo.updateTransactionEvent(id, updates);
      await loadEvents();
    } catch (_) {}
  }

  Future<void> deleteEvent(String id) async {
    try {
      await _repo.deleteTransactionEvent(id);
      await loadEvents();
    } catch (_) {}
  }
}

final eventsNotifierProvider =
    StateNotifierProvider<EventsNotifier, AsyncValue<List<TransactionEvent>>>((ref) {
  final repo = ref.watch(repositoryProvider);
  return EventsNotifier(repo);
});

class DailySummary {
  final String dateKey; // YYYY-MM-DD
  final double todaySales;
  final double todayPurchases;

  const DailySummary({
    required this.dateKey,
    required this.todaySales,
    required this.todayPurchases,
  });

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'todaySales': todaySales,
        'todayPurchases': todayPurchases,
      };

  factory DailySummary.fromJson(Map<String, dynamic> json) => DailySummary(
        dateKey: json['dateKey'] as String? ?? '',
        todaySales: (json['todaySales'] as num? ?? 0.0).toDouble(),
        todayPurchases: (json['todayPurchases'] as num? ?? 0.0).toDouble(),
      );
}

bool isTodayLocal(DateTime dt) {
  if (dt.millisecondsSinceEpoch == 0) return false;
  final nowLocal = DateTime.now().toLocal();
  final local = dt.toLocal();
  return local.year == nowLocal.year &&
      local.month == nowLocal.month &&
      local.day == nowLocal.day;
}

String getTodayDateKey() {
  final now = DateTime.now().toLocal();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
}

final dailySummaryProvider = Provider<DailySummary>((ref) {
  final eventsAsync = ref.watch(eventsNotifierProvider);
  final todayKey = getTodayDateKey();

  double sales = 0.0;
  double purchases = 0.0;

  final events = eventsAsync.value ?? [];
  for (final e in events) {
    if (isTodayLocal(e.date)) {
      if (e.type == LedgerType.sale) {
        sales += e.totalAmount;
      } else if (e.type == LedgerType.purchase) {
        purchases += e.totalAmount;
      }
    }
  }

  final summary = DailySummary(
    dateKey: todayKey,
    todaySales: sales,
    todayPurchases: purchases,
  );

  SharedPreferences.getInstance().then((prefs) {
    prefs.setString('cached_daily_summary', jsonEncode(summary.toJson()));
  }).catchError((_) {});

  return summary;
});

final attributesProvider = FutureProvider<Map<String, List<String>>>((ref) async {
  final repo = ref.watch(repositoryProvider);
  return await repo.getAttributes();
});

class MaterialsNotifier extends StateNotifier<List<String>> {
  final StoreRepository _repo;

  MaterialsNotifier(this._repo) : super([]) {
    _load();
  }

  Future<void> _load() async {
    try {
      final attrs = await _repo.getAttributes();
      if (attrs['materials'] != null) {
        state = attrs['materials']!;
      }
    } catch (_) {}
  }

  void addMaterial(String mat) {
    if (!state.contains(mat)) {
      state = [...state, mat];
    }
  }
}

final materialsProvider = StateNotifierProvider<MaterialsNotifier, List<String>>((ref) {
  final repo = ref.watch(repositoryProvider);
  return MaterialsNotifier(repo);
});

class BrandsNotifier extends StateNotifier<List<String>> {
  final StoreRepository _repo;

  BrandsNotifier(this._repo) : super([]) {
    _load();
  }

  Future<void> _load() async {
    try {
      final attrs = await _repo.getAttributes();
      if (attrs['brands'] != null) {
        state = attrs['brands']!;
      }
    } catch (_) {}
  }

  void addBrand(String brand) {
    if (!state.contains(brand)) {
      state = [...state, brand];
    }
  }
}

final brandsProvider = StateNotifierProvider<BrandsNotifier, List<String>>((ref) {
  final repo = ref.watch(repositoryProvider);
  return BrandsNotifier(repo);
});

final syncRefreshProvider = Provider<void>((ref) {
  final repo = ref.watch(repositoryProvider);
  if (repo is ApiStoreRepository) {
    final engine = OfflineSyncEngine();
    engine.onSyncCompleted = () {
      repo.clearLastFetchedAt();
      ref.invalidate(eventsNotifierProvider);
      ref.invalidate(productsNotifierProvider);
      ref.invalidate(ledgerNotifierProvider);
    };
    engine.onReachabilityChanged = () {
      repo.clearLastFetchedAt();
      ref.invalidate(eventsNotifierProvider);
      ref.invalidate(productsNotifierProvider);
      ref.invalidate(ledgerNotifierProvider);
    };
  }
});

bool isDataStale(WidgetRef ref) {
  final repo = ref.read(repositoryProvider);
  if (repo is ApiStoreRepository) {
    final last = repo.lastFetchedAt;
    if (last == null) return true;
    return DateTime.now().difference(last) > const Duration(seconds: 45);
  }
  return false;
}

class LedgerNotifier extends StateNotifier<AsyncValue<List<LedgerEntry>>> {
  final StoreRepository _repo;

  LedgerNotifier(this._repo) : super(const AsyncValue.loading()) {
    loadLedger();
  }

  Future<void> loadLedger({bool forceRefresh = false}) async {
    if (state is! AsyncData) {
      state = const AsyncValue.loading();
    }
    try {
      final list = await _repo.getLedger(forceRefresh: forceRefresh);
      state = AsyncValue.data(list);
    } catch (e, st) {
      if (state is AsyncData && (state.value?.isNotEmpty ?? false)) {
        // Keep existing cached data on background error
      } else {
        state = AsyncValue.error(e, st);
      }
    }
  }
}

final ledgerNotifierProvider =
    StateNotifierProvider<LedgerNotifier, AsyncValue<List<LedgerEntry>>>((ref) {
  final repo = ref.watch(repositoryProvider);
  return LedgerNotifier(repo);
});
