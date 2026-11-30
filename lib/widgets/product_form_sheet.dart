import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product.dart';
import '../providers/store_providers.dart';

class ProductFormSheet extends ConsumerStatefulWidget {
  final Product? productToEdit;

  const ProductFormSheet({
    super.key,
    this.productToEdit,
  });

  @override
  ConsumerState<ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends ConsumerState<ProductFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _sizeController;
  late TextEditingController _modelController;
  late TextEditingController _costPriceController;
  late TextEditingController _sellingPriceController;
  late TextEditingController _stockController;
  late TextEditingController _alertController;

  String _selectedMaterial = 'Stainless Steel';
  String _selectedBrand = 'Local / Unbranded';
  UnitType _selectedUnit = UnitType.pcs;
  bool _isSaving = false;

  final TextEditingController _dialogController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final p = widget.productToEdit;
    _nameController = TextEditingController(text: p?.name ?? '');
    _sizeController = TextEditingController(text: p?.size ?? '');
    _modelController = TextEditingController(text: p?.modelName ?? '');
    _costPriceController = TextEditingController(text: p?.costPrice.toStringAsFixed(0) ?? '');
    _sellingPriceController = TextEditingController(text: p?.sellingPrice.toStringAsFixed(0) ?? '');
    _stockController = TextEditingController(text: p?.currentStock.toStringAsFixed(0) ?? '0');
    _alertController = TextEditingController(text: p?.minStockAlert.toStringAsFixed(0) ?? '5');

    if (p != null) {
      _selectedMaterial = p.material;
      _selectedBrand = p.brand;
      _selectedUnit = p.unit;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _sizeController.dispose();
    _modelController.dispose();
    _costPriceController.dispose();
    _sellingPriceController.dispose();
    _stockController.dispose();
    _alertController.dispose();
    _dialogController.dispose();
    super.dispose();
  }

  String get _calculatedSku {
    final tempProduct = Product(
      id: 'temp',
      name: _nameController.text.trim(),
      material: _selectedMaterial,
      brand: _selectedBrand,
      size: _sizeController.text.trim(),
      unit: _selectedUnit,
      costPrice: 0,
      sellingPrice: 0,
      currentStock: 0,
      minStockAlert: 0,
    );
    return tempProduct.sku;
  }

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
    final stock = double.tryParse(_stockController.text) ?? 0.0;
    final alert = double.tryParse(_alertController.text) ?? 5.0;

    final isEdit = widget.productToEdit != null;
    final product = Product(
      id: isEdit ? widget.productToEdit!.id : 'p_${DateTime.now().millisecondsSinceEpoch}',
      name: _nameController.text.trim(),
      material: _selectedMaterial,
      brand: _selectedBrand,
      size: _sizeController.text.trim(),
      modelName: _modelController.text.trim().isEmpty ? null : _modelController.text.trim(),
      unit: _selectedUnit,
      costPrice: cost,
      sellingPrice: sell,
      currentStock: stock,
      minStockAlert: alert,
      isActive: isEdit ? widget.productToEdit!.isActive : true,
    );

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      if (isEdit) {
        await ref.read(productsNotifierProvider.notifier).updateProduct(product.id, product.toJson());
      } else {
        await ref.read(productsNotifierProvider.notifier).addProduct(product);
      }

      ref.invalidate(attributesProvider);
      ref.invalidate(productsNotifierProvider);
      ref.invalidate(ledgerNotifierProvider);

      if (mounted) {
        navigator.pop(true);
        messenger.showSnackBar(
          SnackBar(
            content: Text(isEdit ? 'Product updated successfully' : 'New Product added to Catalog'),
            backgroundColor: const Color(0xFF0F766E),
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

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.productToEdit != null ? 'Edit Utensil' : 'Add New Utensil',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Live SKU Preview Badge
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFCCFBF1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF0F766E).withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.qr_code, size: 20, color: Color(0xFF0F766E)),
                    const SizedBox(width: 8),
                    const Text('Auto SKU Preview: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    Text(
                      _calculatedSku,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F766E),
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Name Input
              TextFormField(
                controller: _nameController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Utensil Name *',
                  hintText: 'e.g. Deep Kadhai, Saucepan, Cooker',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                validator: (val) => val == null || val.trim().isEmpty ? 'Name required' : null,
              ),
              const SizedBox(height: 14),

              // Material Dropdown + Inline Add Button
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: selectedMatValue,
                      hint: const Text('Select or Tap + to Add Material'),
                      decoration: const InputDecoration(
                        labelText: 'Material Type *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: materialsList.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedMaterial = val);
                      },
                      validator: (val) => val == null || val.isEmpty ? 'Material required' : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.add),
                    onPressed: _showAddMaterialDialog,
                    tooltip: 'Create New Material',
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Brand Dropdown + Inline Add Button
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: selectedBrandValue,
                      hint: const Text('Select or Tap + to Add Brand'),
                      decoration: const InputDecoration(
                        labelText: 'Brand *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: brandsList.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedBrand = val);
                      },
                      validator: (val) => val == null || val.isEmpty ? 'Brand required' : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.add),
                    onPressed: _showAddBrandDialog,
                    tooltip: 'Create New Brand',
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Size & Model Row
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _sizeController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Size / Capacity *',
                        hintText: 'e.g. 24cm, 3L',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Size required' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _modelController,
                      decoration: const InputDecoration(
                        labelText: 'Model (Optional)',
                        hintText: 'e.g. Futura',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Unit Selector Segmented Control
              const Text('Unit of Measurement *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
              const SizedBox(height: 6),
              SegmentedButton<UnitType>(
                segments: const [
                  ButtonSegment<UnitType>(value: UnitType.pcs, label: Text('PCS')),
                  ButtonSegment<UnitType>(value: UnitType.pkt, label: Text('PKT')),
                  ButtonSegment<UnitType>(value: UnitType.kg, label: Text('KG (Weight)')),
                ],
                selected: {_selectedUnit},
                onSelectionChanged: (val) => setState(() => _selectedUnit = val.first),
              ),
              const SizedBox(height: 16),

              // Price Inputs Row
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _costPriceController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Cost Price (₹) *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      validator: (val) => val == null || double.tryParse(val) == null ? 'Valid cost required' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _sellingPriceController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Selling Price (₹) *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      validator: (val) => val == null || double.tryParse(val) == null ? 'Valid price required' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Stock & Alert Inputs Row
              Row(
                children: [
                  /*Expanded(
                    child: TextFormField(
                      controller: _stockController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: widget.productToEdit != null ? 'Current Stock' : 'Opening Stock *',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixText: _selectedUnit.label,
                      ),
                      validator: (val) => val == null || double.tryParse(val) == null ? 'Valid stock required' : null,
                    ),
                  ),
                  const SizedBox(width: 10),*/
                  Expanded(
                    child: TextFormField(
                      controller: _alertController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Min Alert Threshold *',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixText: _selectedUnit.label,
                      ),
                      validator: (val) => val == null || double.tryParse(val) == null ? 'Valid alert required' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Save Action Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveProduct,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isSaving
                      ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                      : Text(
                          widget.productToEdit != null ? 'Save Changes' : 'Add to Product Catalog',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
