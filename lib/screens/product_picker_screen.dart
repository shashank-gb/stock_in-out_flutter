import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product.dart';
import '../providers/store_providers.dart';
import '../widgets/product_identity_card.dart';
import 'add_product_screen.dart';

class ProductPickerScreen extends ConsumerStatefulWidget {
  final bool isPurchase;
  final List<String> selectedProductIds;

  const ProductPickerScreen({
    super.key,
    this.isPurchase = false,
    this.selectedProductIds = const [],
  });

  @override
  ConsumerState<ProductPickerScreen> createState() => _ProductPickerScreenState();
}

class _ProductPickerScreenState extends ConsumerState<ProductPickerScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedMaterial = 'All';
  bool _showOnlyLowStock = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAddProductScreen() async {
    final Product? newProduct = await Navigator.push<Product>(
      context,
      MaterialPageRoute(builder: (_) => const AddProductScreen()),
    );
    if (newProduct != null && mounted) {
      Navigator.pop(context, newProduct);
    }
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsNotifierProvider);
    final attrsAsync = ref.watch(attributesProvider);
    final attrMaterials = attrsAsync.value?['materials'] ?? [];
    final materialsList = <String>{'All', ...attrMaterials, ...ref.watch(materialsProvider)}.toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          widget.isPurchase ? 'Select Product to Purchase' : 'Select Product for Sale',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          if (widget.isPurchase)
            TextButton.icon(
              onPressed: _openAddProductScreen,
              icon: const Icon(Icons.add_box_outlined, size: 18),
              label: const Text('New Product', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
        ],
      ),
      body: Column(
        children: [
          // Sticky Top Search & Filter Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                // Search Input
                TextField(
                  controller: _searchController,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search by utensil name, material, brand, size or SKU...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),

                // Filter Chips Row
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('Low Stock Only'),
                        selected: _showOnlyLowStock,
                        onSelected: (val) => setState(() => _showOnlyLowStock = val),
                        selectedColor: const Color(0xFFFFF1F2),
                        checkmarkColor: const Color(0xFFE11D48),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: _showOnlyLowStock ? const Color(0xFFE11D48) : Colors.black87,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ...materialsList.map((mat) {
                        final isSel = _selectedMaterial == mat;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(mat),
                            selected: isSel,
                            onSelected: (_) => setState(() => _selectedMaterial = mat),
                            selectedColor: const Color(0xFFCCFBF1),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isSel ? const Color(0xFF0F766E) : Colors.black87,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Product List
          Expanded(
            child: productsAsync.when(
              data: (products) {
                var activeProducts = products.where((p) => p.isActive).toList();
                if (!widget.isPurchase) {
                  activeProducts = activeProducts.where((p) => p.currentStock > 0).toList();
                }

                final filtered = activeProducts.where((p) {
                  if (_showOnlyLowStock && !p.isLowStock) return false;
                  if (_selectedMaterial != 'All' && p.material != _selectedMaterial) return false;

                  final q = _searchController.text.toLowerCase().trim();
                  if (q.isNotEmpty) {
                    final nameMatch = p.name.toLowerCase().contains(q);
                    final skuMatch = p.sku.toLowerCase().contains(q);
                    final brandMatch = p.brand.toLowerCase().contains(q);
                    final matMatch = p.material.toLowerCase().contains(q);
                    final sizeMatch = p.size.toLowerCase().contains(q);
                    final modelMatch = p.modelName?.toLowerCase().contains(q) ?? false;
                    return nameMatch || skuMatch || brandMatch || matMatch || sizeMatch || modelMatch;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  final queryText = _searchController.text.trim();
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('No active products match your search/filter.', style: TextStyle(color: Colors.grey)),
                        if (widget.isPurchase) ...[
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: _openAddProductScreen,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.add_box_outlined, size: 18),
                            label: Text(queryText.isNotEmpty ? '+ Create "$queryText"' : '+ Create New Product'),
                          ),
                        ],
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 80),
                  itemCount: filtered.length,
                  itemBuilder: (context, idx) {
                    final p = filtered[idx];
                    final isSelected = widget.selectedProductIds.contains(p.id);

                    return ProductIdentityCard(
                      product: p,
                      isPurchase: widget.isPurchase,
                      onTap: () => Navigator.pop(context, p),
                      trailing: isSelected
                          ? Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                color: Color(0xFF0F766E),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.check, size: 16, color: Colors.white),
                            )
                          : const Icon(Icons.add_circle_outline, color: Color(0xFF0F766E)),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error loading products: $err')),
            ),
          ),
        ],
      ),
    );
  }
}
