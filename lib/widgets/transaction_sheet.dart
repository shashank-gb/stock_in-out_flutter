import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/product.dart';
import '../providers/store_providers.dart';
import 'quantity_entry_sheet.dart';

class POSCartItem {
  final Product product;
  double quantity;
  double customUnitPrice;

  POSCartItem({
    required this.product,
    required this.quantity,
    required this.customUnitPrice,
  });

  double get lineTotal => quantity * customUnitPrice;
}

class TransactionSheet extends ConsumerStatefulWidget {
  final bool isSale;

  const TransactionSheet({
    super.key,
    required this.isSale,
  });

  @override
  ConsumerState<TransactionSheet> createState() => _TransactionSheetState();
}

class _TransactionSheetState extends ConsumerState<TransactionSheet> {
  final TextEditingController _partyController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  final List<POSCartItem> _cart = [];
  bool _isCompleting = false;

  @override
  void dispose() {
    _partyController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _openQuantitySheetForProduct(Product p, [POSCartItem? existingItem]) {
    final initialQty = existingItem?.quantity ?? (p.unit == UnitType.kg ? 1.000 : 1.0);
    final initialRate = existingItem?.customUnitPrice ?? (widget.isSale ? p.sellingPrice : p.costPrice);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) {
        return QuantityEntryBottomSheet(
          product: p,
          initialQuantity: initialQty,
          initialRate: initialRate,
          isSale: widget.isSale,
          onConfirm: (qty, rate) {
            setState(() {
              final idx = _cart.indexWhere((c) => c.product.id == p.id);
              if (idx >= 0) {
                _cart[idx].quantity = qty;
                _cart[idx].customUnitPrice = rate;
              } else {
                _cart.add(POSCartItem(
                  product: p,
                  quantity: qty,
                  customUnitPrice: rate,
                ));
              }
            });
          },
        );
      },
    );
  }

  double get _cartTotal => _cart.fold<double>(0.0, (sum, item) => sum + item.lineTotal);

  Future<void> _completeTransaction() async {
    if (_isCompleting) return;
    if (_cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cart is empty. Select products first.')),
      );
      return;
    }

    setState(() => _isCompleting = true);

    final reqItems = _cart
        .map((c) => TransactionItemRequest(
              productId: c.product.id,
              productName: c.product.name,
              quantity: c.quantity,
              unit: c.product.unit,
              unitPrice: c.customUnitPrice,
            ))
        .toList();

    final request = TransactionRequest(
      type: widget.isSale ? 'SALE' : 'PURCHASE',
      partyName: _partyController.text.trim().isEmpty ? null : _partyController.text.trim(),
      items: reqItems,
    );

    try {
      await ref.read(productsNotifierProvider.notifier).executeTransaction(request);
      await ref.read(eventsNotifierProvider.notifier).loadEvents();
      await ref.read(ledgerNotifierProvider.notifier).loadLedger();

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${widget.isSale ? "Sale" : "Purchase"} completed! Total: ₹${NumberFormat('#,##0').format(_cartTotal)}',
            ),
            backgroundColor: widget.isSale ? const Color(0xFF15803D) : const Color(0xFF1D4ED8),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final cleanMsg = e.toString().replaceAll('ApiException: ', '').replaceAll('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Transaction failed: $cleanMsg'),
            backgroundColor: const Color(0xFFDC2626),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCompleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsNotifierProvider);
    final theme = Theme.of(context);
    final actionColor = widget.isSale ? const Color(0xFF15803D) : const Color(0xFF1D4ED8);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        children: [
          // Header Row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: actionColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  widget.isSale ? Icons.shopping_bag_outlined : Icons.add_shopping_cart,
                  color: actionColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.isSale ? 'New Sale (POS Checkout)' : 'New Purchase (Stock Arrival)',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      widget.isSale ? 'Tap utensil to enter weight & rate' : 'Tap utensil to enter quantity & rate',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Party Name Input
          TextField(
            controller: _partyController,
            decoration: InputDecoration(
              labelText: widget.isSale ? 'Customer / Party Name (Optional)' : 'Supplier Name (Optional)',
              hintText: widget.isSale ? 'e.g. Ramesh Traders' : 'e.g. Harihar Brass Foundry',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),

          // Search Bar
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Search utensil to add to bill...',
              prefixIcon: Icon(Icons.search, size: 20),
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),

          // Available Products Horizontal Quick Pick List
          productsAsync.when(
            data: (products) {
              final query = _searchController.text.toLowerCase();
              final filtered = products.where((p) {
                if (!p.isActive) return false;
                return p.name.toLowerCase().contains(query) ||
                    p.sku.toLowerCase().contains(query) ||
                    p.size.toLowerCase().contains(query);
              }).toList();

              if (filtered.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text('No matching utensil found', style: TextStyle(fontSize: 11, color: Colors.grey)),
                );
              }

              return SizedBox(
                height: 38,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: filtered.length,
                  itemBuilder: (context, idx) {
                    final p = filtered[idx];
                    final price = widget.isSale ? p.sellingPrice : p.costPrice;
                    return GestureDetector(
                      onTap: () => _openQuantitySheetForProduct(p),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFCCFBF1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF0F766E)),
                        ),
                        child: Row(
                          children: [
                            Text(
                              '${p.name} (${p.size}) ',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              '₹${price.toInt()}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF0F766E)),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.add_circle, size: 16, color: Color(0xFF0F766E)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
            loading: () => const LinearProgressIndicator(),
            error: (_, __) => const SizedBox(),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),

          // Cart Items List
          Expanded(
            child: _cart.isEmpty
                ? const Center(
                    child: Text(
                      'Tap products above to enter quantity & add to bill',
                      style: TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: _cart.length,
                    itemBuilder: (context, idx) {
                      final item = _cart[idx];
                      final p = item.product;

                      return GestureDetector(
                        onTap: () => _openQuantitySheetForProduct(p, item),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${p.name} — ${p.size}',
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${p.unit.formatQuantity(item.quantity)} × ₹${item.customUnitPrice.toInt()}/${p.unit.label}  (Tap row to edit)',
                                      style: const TextStyle(fontSize: 11, color: Color(0xFF0F766E), fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '₹${NumberFormat('#,##0').format(item.lineTotal)}',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, size: 18, color: Colors.grey),
                                onPressed: () => setState(() => _cart.removeAt(idx)),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Sticky Bottom Checkout Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${_cart.length} Line Items',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Text(
                      '₹${NumberFormat('#,##0').format(_cartTotal)}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFFF59E0B)),
                    ),
                  ],
                ),
                const Spacer(),
                ElevatedButton(
                  onPressed: _isCompleting ? null : _completeTransaction,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: actionColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isCompleting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Text(
                          widget.isSale ? 'Complete Sale' : 'Save Purchase',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
