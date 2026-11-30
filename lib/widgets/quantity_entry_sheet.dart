import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/product.dart';

class QuantityEntryBottomSheet extends StatefulWidget {
  final Product product;
  final double initialQuantity;
  final double initialRate;
  final bool isSale;
  final Function(double quantity, double unitPrice) onConfirm;

  const QuantityEntryBottomSheet({
    super.key,
    required this.product,
    required this.initialQuantity,
    required this.initialRate,
    this.isSale = true,
    required this.onConfirm,
  });

  @override
  State<QuantityEntryBottomSheet> createState() => _QuantityEntryBottomSheetState();
}

class _QuantityEntryBottomSheetState extends State<QuantityEntryBottomSheet> {
  late TextEditingController _qtyController;
  late TextEditingController _rateController;
  late double _currentQty;
  late double _currentRate;

  double? _customPill1;
  double? _customPill2;

  @override
  void initState() {
    super.initState();
    _currentQty = widget.initialQuantity;
    _currentRate = widget.initialRate;

    _qtyController = TextEditingController(
      text: _currentQty <= 0.0
          ? ''
          : (widget.product.unit == UnitType.kg
              ? _currentQty.toStringAsFixed(3)
              : _currentQty.toInt().toString()),
    );
    _rateController = TextEditingController(
      text: _currentRate.toStringAsFixed(0),
    );

    _loadCustomPills();
  }

  Future<void> _loadCustomPills() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() {
          _customPill1 = prefs.getDouble('custom_adjust_pill_1');
          _customPill2 = prefs.getDouble('custom_adjust_pill_2');
        });
      }
    } catch (_) {}
  }

  Future<void> _saveCustomPill(int slotIndex, double? value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'custom_adjust_pill_$slotIndex';
      if (value == null) {
        await prefs.remove(key);
      } else {
        await prefs.setDouble(key, value);
      }
      if (mounted) {
        setState(() {
          if (slotIndex == 1) _customPill1 = value;
          if (slotIndex == 2) _customPill2 = value;
        });
      }
    } catch (_) {}
  }

  void _showCustomPillPrompt(int slotIndex, double? currentValue) {
    final textCtrl = TextEditingController(
      text: currentValue != null
          ? (widget.product.unit == UnitType.kg
              ? currentValue.toStringAsFixed(3)
              : (currentValue % 1 == 0 ? currentValue.toInt().toString() : currentValue.toString()))
          : '',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Custom Quick-Pill $slotIndex'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter a fixed quantity (${widget.product.unit.label}) for 1-tap POS checkout selection:',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Quantity (${widget.product.unit.label})',
                hintText: widget.product.unit == UnitType.kg ? 'e.g. 0.750 or 1.5' : 'e.g. 12 or 25',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          if (currentValue != null)
            TextButton(
              onPressed: () {
                _saveCustomPill(slotIndex, null);
                Navigator.pop(ctx);
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Clear'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final parsed = double.tryParse(textCtrl.text.trim());
              if (parsed != null && parsed > 0) {
                _saveCustomPill(slotIndex, parsed);
                Navigator.pop(ctx);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F766E),
              foregroundColor: Colors.white,
            ),
            child: const Text('Save Pill'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  double get _calculatedSubtotal => _currentQty * _currentRate;

  bool get _isExceedingStock =>
      widget.isSale && _currentQty > widget.product.currentStock;

  bool get _isValidQty => _currentQty > 0 && !_isExceedingStock;

  void _addQuickQuantity(double delta) {
    var newQty = _currentQty + delta;
    if (widget.isSale && newQty > widget.product.currentStock) {
      newQty = widget.product.currentStock; // Clamp to available stock
    }

    setState(() {
      _currentQty = newQty;
      _qtyController.text = widget.product.unit == UnitType.kg
          ? _currentQty.toStringAsFixed(3)
          : _currentQty.toInt().toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isKg = widget.product.unit == UnitType.kg;
    final currencyFormatter = NumberFormat.currency(symbol: '₹', locale: 'en_IN', decimalDigits: 0);

    return SingleChildScrollView(
      child: Container(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: Name, SKU, & Live Available Stock Badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.product.name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.product.brand}  •  SKU: ${widget.product.sku}',
                        style: const TextStyle(fontSize: 11, color: Colors.grey, fontFamily: 'monospace'),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: widget.product.isLowStock ? const Color(0xFFFFF1F2) : const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: widget.product.isLowStock ? const Color(0xFFFECDD3) : const Color(0xFF86EFAC),
                    ),
                  ),
                  child: Text(
                    'Stock: ${widget.product.formattedStock}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: widget.product.isLowStock ? const Color(0xFFE11D48) : const Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Large Auto-Focused Quantity Input Field
            const Text('Enter Quantity / Weight', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 6),
            TextField(
              controller: _qtyController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: _isExceedingStock ? const Color(0xFFDC2626) : const Color(0xFF0F766E),
              ),
              onChanged: (val) {
                final q = double.tryParse(val);
                setState(() {
                  _currentQty = q ?? 0.0;
                });
              },
              decoration: InputDecoration(
                hintText: '0',
                suffixText: widget.product.unit.label,
                suffixStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                border: const OutlineInputBorder(),
                errorText: _isExceedingStock
                    ? 'Exceeds available stock: ${widget.product.formattedStock}'
                    : (_currentQty <= 0 ? 'Please enter a valid quantity (>0)' : null),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),

            // Unit-Aware Quick Add Pills + Custom Pills
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (isKg) ...[
                  _buildQuickAddPill('+100g', 0.100),
                  _buildQuickAddPill('+250g', 0.250),
                  _buildQuickAddPill('+500g', 0.500),
                  _buildQuickAddPill('+1kg', 1.000),
                ] else ...[
                  _buildQuickAddPill('+1', 1.0),
                  _buildQuickAddPill('+2', 2.0),
                  _buildQuickAddPill('+5', 5.0),
                  _buildQuickAddPill('+10', 10.0),
                ],
                _buildCustomPillSlot(1, _customPill1),
                _buildCustomPillSlot(2, _customPill2),
              ],
            ),
            const SizedBox(height: 16),

            // Editable Unit Rate Field
            TextField(
              controller: _rateController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              onChanged: (val) {
                final r = double.tryParse(val);
                if (r != null && r >= 0) {
                  setState(() => _currentRate = r);
                }
              },
              decoration: InputDecoration(
                labelText: 'Unit Rate (₹ / ${widget.product.unit.label})',
                helperText: 'Override price if metal market rate fluctuates',
                border: const OutlineInputBorder(),
                isDense: true,
                prefixText: '₹ ',
              ),
            ),
            const SizedBox(height: 16),

            // Live Calculated Subtotal & Add Button
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Subtotal', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        Text(
                          currencyFormatter.format(_calculatedSubtotal),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: _isValidQty ? const Color(0xFF0F766E) : Colors.grey,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _isValidQty
                        ? () {
                            widget.onConfirm(_currentQty, _currentRate);
                            Navigator.of(context).pop();
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F766E),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade300,
                      minimumSize: const Size(120, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Add to Bill', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAddPill(String label, double delta) {
    final bool canAdd = !widget.isSale || (_currentQty + delta <= widget.product.currentStock);

    return ActionChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: canAdd ? const Color(0xFF0F766E) : Colors.grey,
        ),
      ),
      backgroundColor: canAdd ? const Color(0xFFCCFBF1) : Colors.grey.shade200,
      side: BorderSide.none,
      onPressed: canAdd ? () => _addQuickQuantity(delta) : null,
    );
  }

  Widget _buildCustomPillSlot(int slotIndex, double? value) {
    if (value == null) {
      return ActionChip(
        avatar: const Icon(Icons.add_circle_outline, size: 16, color: Color(0xFF1D4ED8)),
        label: Text('+ Custom $slotIndex', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8))),
        backgroundColor: const Color(0xFFDBEAFE),
        side: BorderSide.none,
        onPressed: () => _showCustomPillPrompt(slotIndex, null),
      );
    }

    final bool canAdd = !widget.isSale || (_currentQty + value <= widget.product.currentStock);
    final formattedVal = widget.product.unit == UnitType.kg
        ? (value >= 1.0 ? '${value.toStringAsFixed(1)}kg' : '${(value * 1000).toInt()}g')
        : (value % 1 == 0 ? '${value.toInt()}' : value.toString());

    return GestureDetector(
      onLongPress: () => _showCustomPillPrompt(slotIndex, value),
      child: Tooltip(
        message: 'Tap to apply. Long-press to edit/clear Custom $slotIndex.',
        child: ActionChip(
          avatar: const Icon(Icons.edit, size: 14, color: Color(0xFF1D4ED8)),
          label: Text(
            '+ $formattedVal',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: canAdd ? const Color(0xFF1D4ED8) : Colors.grey,
            ),
          ),
          backgroundColor: canAdd ? const Color(0xFFDBEAFE) : Colors.grey.shade200,
          side: const BorderSide(color: Color(0xFF93C5FD)),
          onPressed: canAdd ? () => _addQuickQuantity(value) : null,
        ),
      ),
    );
  }
}
