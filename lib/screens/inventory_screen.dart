import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product.dart';
import '../providers/store_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/product_identity_card.dart';
import 'add_product_screen.dart';
import 'create_transaction_screen.dart';
import 'product_detail_screen.dart';
import 'stock_adjust_screen.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(inventoryFilterProvider).searchQuery;
    _searchController = TextEditingController(text: initialQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAddProductScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddProductScreen()),
    );
  }

  void _openStockAdjustScreen(Product product) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StockAdjustScreen(product: product)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsNotifierProvider);
    final attrsAsync = ref.watch(attributesProvider);
    final attrMaterials = attrsAsync.value?['materials'] ?? [];
    final materialsList = <String>{'All', ...attrMaterials, ...ref.watch(materialsProvider)}.toList();

    final filterState = ref.watch(inventoryFilterProvider);
    final filterNotifier = ref.read(inventoryFilterProvider.notifier);

    final allProducts = productsAsync.value ?? [];
    final activeProducts = allProducts.where((p) => p.isActive).toList();
    final lowStockCount = activeProducts.where((p) => p.isLowStock).length;
    final outOfStockCount = activeProducts.where((p) => p.currentStock <= 0).length;
    final inactiveCount = allProducts.where((p) => !p.isActive).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Utensil Catalog & Stock Alerts', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(productsNotifierProvider.notifier).loadProducts(),
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Column(
          children: [
            // Top Inventory Snapshot Strip (3-Metric Summary Bar)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  _buildMicroKpiPill(
                    title: 'Total SKUs',
                    value: '${activeProducts.length}',
                    icon: Icons.inventory_2_rounded,
                    iconColor: const Color(0xFF0F172A),
                    bgColor: Colors.white,
                    borderColor: const Color(0xFFE2E8F0),
                  ),
                  const SizedBox(width: 8),
                  _buildMicroKpiPill(
                    title: 'Low Stock',
                    value: '$lowStockCount',
                    icon: Icons.warning_amber_rounded,
                    iconColor: const Color(0xFFD97706),
                    bgColor: const Color(0xFFFFFBEB),
                    borderColor: const Color(0xFFFDE68A),
                    isSelected: filterState.showOnlyLowStock,
                    onTap: () => filterNotifier.toggleLowStockFilter(),
                  ),
                  const SizedBox(width: 8),
                  _buildMicroKpiPill(
                    title: 'Out of Stock',
                    value: '$outOfStockCount',
                    icon: Icons.error_outline_rounded,
                    iconColor: const Color(0xFFE11D48),
                    bgColor: const Color(0xFFFFF1F2),
                    borderColor: const Color(0xFFFECDD3),
                    isSelected: filterState.showOnlyLowStock && outOfStockCount > 0,
                    onTap: () => filterNotifier.toggleLowStockFilter(),
                  ),
                ],
              ),
            ),

            // Search & Filter Controls Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Rounded Search Field (28px radius)
                  TextField(
                    controller: _searchController,
                    onChanged: (q) => filterNotifier.setSearchQuery(q),
                    decoration: InputDecoration(
                      hintText: 'Search by utensil name, brand, size or SKU...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                filterNotifier.setSearchQuery('');
                                FocusScope.of(context).unfocus();
                              },
                            )
                          : null,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Material Filter Chips Bar with Item Counts
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...materialsList.map((mat) {
                          final isSel = filterState.selectedMaterial == mat;
                          final count = mat == 'All'
                              ? activeProducts.length
                              : activeProducts.where((p) => p.material == mat).length;

                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text('$mat ($count)'),
                              selected: isSel,
                              onSelected: (_) => filterNotifier.setSelectedMaterial(mat),
                              selectedColor: const Color(0xFFCCFBF1),
                              labelStyle: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isSel ? const Color(0xFF0F766E) : const Color(0xFF475569),
                              ),
                            ),
                          );
                        }),
                        const SizedBox(width: 8),
                        // Secondary Status Toggle Pill (Show Inactive)
                        FilterChip(
                          label: Text('Inactive ($inactiveCount)'),
                          selected: filterState.showInactive,
                          onSelected: (_) => filterNotifier.toggleInactiveFilter(),
                          selectedColor: const Color(0xFFFEF3C7),
                          checkmarkColor: const Color(0xFFB45309),
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: filterState.showInactive ? const Color(0xFFB45309) : const Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Catalog Products List using ProductIdentityCard
            Expanded(
              child: productsAsync.when(
                data: (products) {
                  final filtered = products.where((p) {
                    if (filterState.showInactive) {
                      if (p.isActive) return false;
                    } else {
                      if (!p.isActive) return false;
                    }

                    if (filterState.showOnlyLowStock && !p.isLowStock) return false;

                    if (filterState.selectedMaterial != 'All' && p.material != filterState.selectedMaterial) {
                      return false;
                    }

                    if (filterState.searchQuery.isNotEmpty) {
                      final q = filterState.searchQuery.toLowerCase();
                      return p.name.toLowerCase().contains(q) ||
                          p.sku.toLowerCase().contains(q) ||
                          p.brand.toLowerCase().contains(q) ||
                          p.size.toLowerCase().contains(q);
                    }

                    return true;
                  }).toList();

                  if (filtered.isEmpty) {
                    return SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(32),
                      child: const Center(
                        child: Text('No utensil items match the selected filter.', style: TextStyle(color: Colors.grey)),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 80),
                    itemCount: filtered.length,
                    itemBuilder: (context, idx) {
                      final p = filtered[idx];
                      final bool isOutOfStock = p.currentStock <= 0;

                      return ProductIdentityCard(
                        product: p,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => ProductDetailScreen(product: p)),
                        ),
                        trailing: PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert, color: Colors.grey),
                          onSelected: (val) {
                            if (val == 'sale') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => CreateTransactionScreen(initialIsSale: true, initialProduct: p)),
                              );
                            } else if (val == 'purchase') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => CreateTransactionScreen(initialIsSale: false, initialProduct: p)),
                              );
                            } else if (val == 'adjust') {
                              _openStockAdjustScreen(p);
                            } else if (val == 'edit') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => ProductDetailScreen(product: p)),
                              );
                            } else if (val == 'toggle_active') {
                              ref.read(productsNotifierProvider.notifier).updateProduct(p.id, {
                                'is_active': !p.isActive,
                              });
                            }
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'sale',
                              enabled: !isOutOfStock,
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.arrow_upward_rounded,
                                    size: 18,
                                    color: isOutOfStock ? AppColors.inkMuted : const Color(0xFF059669),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'New Sale',
                                    style: TextStyle(
                                      color: isOutOfStock ? AppColors.inkMuted : AppColors.inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'purchase',
                              child: Row(
                                children: [
                                  Icon(Icons.arrow_downward_rounded, size: 18, color: Color(0xFF2563EB)),
                                  SizedBox(width: 8),
                                  Text('New Purchase'),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'adjust',
                              child: Row(
                                children: [
                                  Icon(Icons.tune, size: 18, color: Color(0xFF0F766E)),
                                  SizedBox(width: 8),
                                  Text('Adjust Stock'),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_note, size: 18),
                                  SizedBox(width: 8),
                                  Text('Edit Details'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'toggle_active',
                              child: Row(
                                children: [
                                  Icon(
                                    p.isActive ? Icons.visibility_off : Icons.visibility,
                                    size: 18,
                                    color: p.isActive ? Colors.red : Colors.green,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(p.isActive ? 'Mark Inactive' : 'Restore Active'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(child: Text('Error: $err')),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddProductScreen,
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New Product', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildMicroKpiPill({
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required Color borderColor,
    bool isSelected = false,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? iconColor.withOpacity(0.12) : bgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? iconColor : borderColor,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: iconColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
