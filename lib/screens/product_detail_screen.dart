import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/product.dart';
import '../providers/store_providers.dart';
import 'stock_adjust_screen.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  final Product product;

  const ProductDetailScreen({
    super.key,
    required this.product,
  });

  @override
  ConsumerState<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _costController;
  late TextEditingController _sellController;
  late TextEditingController _alertController;

  late bool _isActive;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _costController = TextEditingController(text: p.costPrice.toStringAsFixed(0));
    _sellController = TextEditingController(text: p.sellingPrice.toStringAsFixed(0));
    _alertController = TextEditingController(text: p.minStockAlert.toStringAsFixed(0));
    _isActive = p.isActive;
  }

  @override
  void dispose() {
    _costController.dispose();
    _sellController.dispose();
    _alertController.dispose();
    super.dispose();
  }

  double get _currentCost => double.tryParse(_costController.text) ?? 0.0;
  double get _currentSell => double.tryParse(_sellController.text) ?? 0.0;
  double get _calculatedProfit => _currentSell - _currentCost;
  double get _calculatedMarginPct => _currentSell > 0 ? (_calculatedProfit / _currentSell * 100) : 0.0;

  Future<void> _saveChanges() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final updates = {
      'name': widget.product.name,
      'modelName': widget.product.modelName,
      'materialName': widget.product.material,
      'brandName': widget.product.brand,
      'sizeLabel': widget.product.size,
      'unitType': widget.product.unit.name.toUpperCase(),
      'costPrice': _currentCost,
      'sellingPrice': _currentSell,
      'minStockAlert': double.tryParse(_alertController.text) ?? 5.0,
      'isActive': _isActive,
    };

    try {
      await ref.read(productsNotifierProvider.notifier).updateProduct(widget.product.id, updates);
      ref.invalidate(productsNotifierProvider);
      ref.invalidate(attributesProvider);
      ref.invalidate(ledgerNotifierProvider);

      if (mounted) {
        navigator.pop(true);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Product details updated successfully'),
            backgroundColor: Color(0xFF0F766E),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final cleanMsg = e.toString().replaceAll('ApiException: ', '').replaceAll('Exception: ', '');
        messenger.showSnackBar(
          SnackBar(
            content: Text('Failed to update product: $cleanMsg'),
            backgroundColor: const Color(0xFFDC2626),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = NumberFormat.currency(symbol: '₹', locale: 'en_IN', decimalDigits: 0);
    final p = widget.product;
    final isProfitPositive = _calculatedProfit >= 0;

    final ledgerAsync = ref.watch(ledgerNotifierProvider);
    final productLedger = (ledgerAsync.value ?? [])
        .where((l) => l.productId == p.id)
        .take(5)
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Adjust Stock',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => StockAdjustScreen(product: p)),
              );
            },
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Card: Product Identity (Read-Only) & Stock
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Badges Row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // SKU Badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFCCFBF1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  p.sku,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF0F766E),
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ),

                              // Stock Badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: p.isLowStock
                                      ? const Color(0xFFFFF1F2)
                                      : const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Stock: ${p.formattedStock}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: p.isLowStock
                                        ? const Color(0xFFDC2626)
                                        : const Color(0xFF15803D),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Read-Only Product Identity Summary
                          Text(p.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          if (p.modelName != null && p.modelName!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text('Model: ${p.modelName}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                          const SizedBox(height: 10),

                          // Material, Brand, Size Badges
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _buildInfoChip(Icons.category_outlined, 'Material', p.material, const Color(0xFFFEF3C7), const Color(0xFFB45309)),
                              _buildInfoChip(Icons.branding_watermark_outlined, 'Brand', p.brand, const Color(0xFFF1F5F9), Colors.black87),
                              _buildInfoChip(Icons.straighten_outlined, 'Size/Unit', '${p.size} (${p.unit.label})', const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Live Profit Margin Calculation Banner
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isProfitPositive ? const Color(0xFFF0FDF4) : const Color(0xFFFFF1F2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isProfitPositive ? const Color(0xFFBBF7D0) : const Color(0xFFFECDD3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isProfitPositive ? Icons.trending_up : Icons.trending_down,
                                  color: isProfitPositive ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Live Profit Margin:',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${currencyFormatter.format(_calculatedProfit)} per unit (${_calculatedMarginPct.toStringAsFixed(1)}%)',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          color: isProfitPositive ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Editable Pricing Section
                    const Text('Pricing & Margin Settings', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _costController,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'Cost Price (₹) *',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  validator: (val) => val == null || val.trim().isEmpty ? 'Cost price required' : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _sellController,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'Selling Price (₹) *',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  validator: (val) => val == null || val.trim().isEmpty ? 'Selling price required' : null,
                                ),
                              ),
                            ],
                          ),
                          if (_currentSell < _currentCost) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF1F2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFDC2626)),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Warning: Selling price is lower than cost price (selling at loss)',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFDC2626)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Editable Operational Settings (Alert Threshold & Active Switch)
                    const Text('Operational Thresholds & Status', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        children: [
                          // Min Stock Alert Threshold
                          TextFormField(
                            controller: _alertController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Low Stock Alert Threshold *',
                              hintText: 'e.g. 5',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            validator: (val) => val == null || val.trim().isEmpty ? 'Alert threshold required' : null,
                          ),
                          const SizedBox(height: 12),

                          // Active Status Switch
                          SwitchListTile(
                            title: const Text('Catalog Active Status', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                            subtitle: const Text('Inactive utensils are hidden from sales checkout but retain history', style: TextStyle(fontSize: 11)),
                            value: _isActive,
                            onChanged: (val) => setState(() => _isActive = val),
                            activeColor: const Color(0xFF0F766E),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Recent Product Stock Movements
                    const Text('Recent Stock Movements', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    if (productLedger.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('No stock movements recorded for this item yet.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      )
                    else
                      Column(
                        children: productLedger.map((e) {
                          final isSale = e.type == LedgerType.sale;
                          final isPurchase = e.type == LedgerType.purchase;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isSale
                                        ? const Color(0xFFDCFCE7)
                                        : (isPurchase ? const Color(0xFFDBEAFE) : const Color(0xFFFEF3C7)),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    e.type.label,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: isSale
                                          ? const Color(0xFF15803D)
                                          : (isPurchase ? const Color(0xFF1D4ED8) : const Color(0xFFB45309)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    DateFormat('dd MMM yyyy, hh:mm a').format(e.timestamp),
                                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                                ),
                                Text(
                                  '${e.unit.formatQuantity(e.quantity)} (₹${currencyFormatter.format(e.amount)})',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),
              ),
            ),

            // Sticky Bottom Save Bar
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -2)),
                ],
              ),
              child: SafeArea(
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : _saveChanges,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F766E),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.check_circle_outline, size: 20),
                    label: Text(
                      _isSaving ? 'Saving Changes...' : 'Save Changes',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, String value, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg.withOpacity(0.7)),
          ),
          Text(
            value,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg),
          ),
        ],
      ),
    );
  }
}
