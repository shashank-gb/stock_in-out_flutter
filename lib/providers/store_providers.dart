import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product.dart';
import '../repositories/store_repository.dart';

/// CODE-ONLY CONFIGURATION FLAGS:
/// Flip these boolean flags in code during testing/development.
final useMockDataProvider = StateProvider<bool>((ref) => false);
final emptyMockDataProvider = StateProvider<bool>((ref) => false);
final apiBaseUrlProvider = StateProvider<String>((ref) => 'http://stock-in-out-okgz.onrender.com/api/v1');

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

  Future<void> loadProducts() async {
    state = const AsyncValue.loading();
    try {
      final list = await _repo.getProducts();
      state = AsyncValue.data(list);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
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

  Future<void> loadEvents() async {
    state = const AsyncValue.loading();
    try {
      final list = await _repo.getTransactionEvents();
      state = AsyncValue.data(list);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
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

class LedgerNotifier extends StateNotifier<AsyncValue<List<LedgerEntry>>> {
  final StoreRepository _repo;

  LedgerNotifier(this._repo) : super(const AsyncValue.loading()) {
    loadLedger();
  }

  Future<void> loadLedger() async {
    state = const AsyncValue.loading();
    try {
      final list = await _repo.getLedger();
      state = AsyncValue.data(list);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final ledgerNotifierProvider =
    StateNotifierProvider<LedgerNotifier, AsyncValue<List<LedgerEntry>>>((ref) {
  final repo = ref.watch(repositoryProvider);
  return LedgerNotifier(repo);
});
