import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/product.dart';
import '../providers/store_providers.dart';

class AddProductScreen extends ConsumerStatefulWidget {
  const AddProductScreen({super.key});

  @override
  ConsumerState<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends ConsumerState<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  final TextEditingController _costPriceController = TextEditingController();
  final TextEditingController _sellingPriceController = TextEditingController();
  final TextEditingController _alertController = TextEditingController();
  final TextEditingController _sizeController = TextEditingController();

  String _selectedMaterial = 'Stainless Steel';
  String _selectedBrand = 'Local / Unbranded';
  UnitType _selectedUnit = UnitType.pcs;
  bool _isSaving = false;

  final TextEditingController _dialogController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _modelController.dispose();
    _costPriceController.dispose();
    _sellingPriceController.dispose();
    _alertController.dispose();
    _sizeController.dispose();
    _dialogController.dispose();
    super.dispose();
  }

  double get _currentCost => double.tryParse(_costPriceController.text) ?? 0.0;
  double get _currentSell => double.tryParse(_sellingPriceController.text) ?? 0.0;
  double get _calculatedProfit => _currentSell - _currentCost;
  double get _calculatedMarginPct => _currentSell > 0 ? (_calculatedProfit / _currentSell * 100) : 0.0;

  void _showAddMaterialDialog() {
    _dialogController.clear();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add New Material Type'),
        content: TextField(
          controller: _dialogController,
          decoration: const InputDecoration(
            hintText: 'e.g. Bronze, Titanium, Glass',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final newMat = _dialogController.text.trim();
              if (newMat.isNotEmpty) {
                ref.read(materialsProvider.notifier).addMaterial(newMat);
                setState(() => _selectedMaterial = newMat);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _showAddBrandDialog() {
    _dialogController.clear();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add New Brand'),
        content: TextField(
          controller: _dialogController,
          decoration: const InputDecoration(
            hintText: 'e.g. Milton, Wonderchef, Nirali',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final newBrand = _dialogController.text.trim();
              if (newBrand.isNotEmpty) {
                ref.read(brandsProvider.notifier).addBrand(newBrand);
                setState(() => _selectedBrand = newBrand);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveProduct() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final cost = double.tryParse(_costPriceController.text) ?? 0.0;
    final sell = double.tryParse(_sellingPriceController.text) ?? 0.0;
    final alert = double.tryParse(_alertController.text) ?? 5.0;

    final product = Product(
      id: 'p_${DateTime.now().millisecondsSinceEpoch}',
      name: _nameController.text.trim(),
      material: _selectedMaterial,
      brand: _selectedBrand,
      size: _sizeController.text.trim(),
      modelName: _modelController.text.trim().isEmpty ? null : _modelController.text.trim(),
      unit: _selectedUnit,
      costPrice: cost,
      sellingPrice: sell,
      currentStock: 0.0, // Hardcoded opening stock = 0.0 (added via Purchase transaction)
      minStockAlert: alert,
      isActive: true,
    );

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      await ref.read(productsNotifierProvider.notifier).addProduct(product);

      ref.invalidate(attributesProvider);
      ref.invalidate(productsNotifierProvider);
      ref.invalidate(ledgerNotifierProvider);

      if (mounted) {
        navigator.pop(product);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('New Product added to Catalog successfully'),
            backgroundColor: Color(0xFF0F766E),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final cleanMsg = e.toString().replaceAll('ApiException: ', '').replaceAll('Exception: ', '');
        messenger.showSnackBar(
          SnackBar(
            content: Text('Failed to save product: $cleanMsg'),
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
    final attrsAsync = ref.watch(attributesProvider);
    final attrMaterials = attrsAsync.value?['materials'] ?? [];
    final attrBrands = attrsAsync.value?['brands'] ?? [];

    final materialsList = {...attrMaterials, ...ref.watch(materialsProvider)}.toList();
    final brandsList = {...attrBrands, ...ref.watch(brandsProvider)}.toList();

    final selectedMatValue = materialsList.contains(_selectedMaterial)
        ? _selectedMaterial
        : (materialsList.isNotEmpty ? materialsList.first : null);

    final selectedBrandValue = brandsList.contains(_selectedBrand)
        ? _selectedBrand
        : (brandsList.isNotEmpty ? brandsList.first : null);

    final isProfitPositive = _calculatedProfit >= 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Add New Utensil', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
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
                    // Card 1: Utensil Identity
                    const Text('1. Utensil Identity', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Utensil Name *',
                              hintText: 'e.g. Deep Kadhai, Saucepan, Cooker',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            validator: (val) => val == null || val.trim().isEmpty ? 'Name required' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _modelController,
                            decoration: const InputDecoration(
                              labelText: 'Model / Variant (Optional)',
                              hintText: 'e.g. Heavy Duty, Platina, Futura',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Material Dropdown + Add (Overflow Protected)
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  value: selectedMatValue,
                                  hint: const Text('Select or Tap + to Add Material', overflow: TextOverflow.ellipsis, maxLines: 1),
                                  decoration: const InputDecoration(
                                    labelText: 'Material Type *',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: materialsList
                                      .map((m) => DropdownMenuItem(
                                            value: m,
                                            child: Text(m, overflow: TextOverflow.ellipsis, maxLines: 1),
                                          ))
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) setState(() => _selectedMaterial = val);
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                icon: const Icon(Icons.add),
                                onPressed: _showAddMaterialDialog,
                                tooltip: 'Create Material',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Brand Dropdown + Add (Overflow Protected)
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  value: selectedBrandValue,
                                  hint: const Text('Select or Tap + to Add Brand', overflow: TextOverflow.ellipsis, maxLines: 1),
                                  decoration: const InputDecoration(
                                    labelText: 'Brand *',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: brandsList
                                      .map((b) => DropdownMenuItem(
                                            value: b,
                                            child: Text(b, overflow: TextOverflow.ellipsis, maxLines: 1),
                                          ))
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) setState(() => _selectedBrand = val);
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                icon: const Icon(Icons.add),
                                onPressed: _showAddBrandDialog,
                                tooltip: 'Create Brand',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Size & Unit Segmented Selector
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _sizeController,
                                  decoration: const InputDecoration(
                                    labelText: 'Size / Capacity *',
                                    hintText: 'e.g. 24cm, 2.5 kg, 5L',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  validator: (val) => val == null || val.trim().isEmpty ? 'Size required' : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<UnitType>(
                                  isExpanded: true,
                                  value: _selectedUnit,
                                  decoration: const InputDecoration(
                                    labelText: 'Unit *',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: UnitType.values
                                      .map((u) => DropdownMenuItem(value: u, child: Text(u.label, overflow: TextOverflow.ellipsis, maxLines: 1)))
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) setState(() => _selectedUnit = val);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Card 2: Pricing & Live Margin
                    const Text('2. Pricing & Profit Margin', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _costPriceController,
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
                                  controller: _sellingPriceController,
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
                          const SizedBox(height: 12),

                          // Live Margin Preview Banner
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
                                        'Estimated Margin:',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey),
                                      ),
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

                    // Card 3: Stock Threshold
                    const Text('3. Inventory Alert Threshold', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: TextFormField(
                        controller: _alertController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Low Stock Alert Threshold *',
                          hintText: 'e.g. 5',
                          helperText: 'Initial stock is added via Purchase Arrival. Set alert threshold here.',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        validator: (val) => val == null || val.trim().isEmpty ? 'Alert threshold required' : null,
                      ),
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
                    onPressed: _isSaving ? null : _saveProduct,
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
                      _isSaving ? 'Saving Product...' : 'Save Product to Catalog',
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
}
