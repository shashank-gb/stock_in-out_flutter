import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/product.dart';
import '../providers/store_providers.dart';

class StockAdjustScreen extends ConsumerStatefulWidget {
  final Product product;

  const StockAdjustScreen({
    super.key,
    required this.product,
  });

  @override
  ConsumerState<StockAdjustScreen> createState() => _StockAdjustScreenState();
}

class _StockAdjustScreenState extends ConsumerState<StockAdjustScreen> {
  bool _isAdding = true;
  late TextEditingController _qtyController;
  late TextEditingController _noteController;
  double _currentQty = 0.0;
  String _selectedReason = 'Physical Count Correction';
  String? _errorMessage;
  bool _isSubmitting = false;

  double? _customPill1;
  double? _customPill2;

  final List<String> _reasons = [
    'Physical Count Correction',
    'Damaged / Dented',
    'Sample / Gift',
    'Returned',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _qtyController = TextEditingController(text: ''); // Empty by default
    _noteController = TextEditingController();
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

  @override
  void dispose() {
    _qtyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _addQuickQuantity(double delta) {
    var newQty = _currentQty + delta;
    if (newQty < 0) newQty = 0;
    setState(() {
      _errorMessage = null;
      _currentQty = newQty;
      _qtyController.text = widget.product.unit == UnitType.kg
          ? _currentQty.toStringAsFixed(3)
          : (_currentQty % 1 == 0 ? _currentQty.toInt().toString() : _currentQty.toString());
    });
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
              'Enter a fixed quantity (${widget.product.unit.label}) for 1-tap stock adjustments:',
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

  Future<void> _submitAdjustment() async {
    if (_isSubmitting) return;

    final qty = double.tryParse(_qtyController.text);
    if (qty == null || qty <= 0) {
      setState(() {
        _errorMessage = 'Please enter a valid quantity (>0)';
      });
      return;
    }

    if (!_isAdding && qty > widget.product.currentStock) {
      setState(() {
        _errorMessage = 'Insufficient stock: only ${widget.product.formattedStock} available';
      });
      return;
    }

    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });

    final delta = _isAdding ? qty : -qty;
    final reasonText = _noteController.text.trim().isNotEmpty
        ? '$_selectedReason (${_noteController.text.trim()})'
        : _selectedReason;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      await ref
          .read(productsNotifierProvider.notifier)
          .adjustStock(widget.product.id, delta, reasonText);

      await ref.read(eventsNotifierProvider.notifier).loadEvents();
      await ref.read(ledgerNotifierProvider.notifier).loadLedger();

      ref.invalidate(productsNotifierProvider);
      ref.invalidate(eventsNotifierProvider);
      ref.invalidate(ledgerNotifierProvider);

      if (mounted) {
        navigator.pop(true);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Stock adjusted successfully: ${_isAdding ? "increased" : "decreased"} by ${widget.product.unit.formatQuantity(qty)}',
            ),
            backgroundColor: const Color(0xFF0F766E),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e
              .toString()
              .replaceAll('ApiException: ', '')
              .replaceAll('Exception: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isKg = widget.product.unit == UnitType.kg;
    final p = widget.product;

    final inputQty = double.tryParse(_qtyController.text) ?? 0.0;
    final newBalance = _isAdding
        ? (p.currentStock + inputQty)
        : (p.currentStock - inputQty);
    final isNegativeBalance = newBalance < 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Adjust Stock', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Product & Live Stock Preview Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 6, offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      Text(
                                        p.name,
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE2E8F0),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          p.size,
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF334155)),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${p.brand}  •  ${p.material}  •  SKU: ${p.sku}',
                                    style: const TextStyle(fontSize: 11, color: Colors.grey, fontFamily: 'monospace'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Before -> After Live Stock Preview Banner
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isNegativeBalance ? const Color(0xFFFFF1F2) : const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isNegativeBalance ? const Color(0xFFFECDD3) : const Color(0xFFBBF7D0),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Current Available:', style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600)),
                                  Text(
                                    p.formattedStock,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                  ),
                                ],
                              ),
                              const Icon(Icons.arrow_forward, color: Colors.grey, size: 20),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text('New Balance:', style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600)),
                                  Text(
                                    p.unit.formatQuantity(newBalance),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: isNegativeBalance ? const Color(0xFFE11D48) : const Color(0xFF059669),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Add vs Deduct Segmented Control
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment<bool>(
                          value: true,
                          label: Text('+ Add Stock', style: TextStyle(fontWeight: FontWeight.bold)),
                          icon: Icon(Icons.add_circle_outline),
                        ),
                        ButtonSegment<bool>(
                          value: false,
                          label: Text('- Deduct Stock', style: TextStyle(fontWeight: FontWeight.bold)),
                          icon: Icon(Icons.remove_circle_outline),
                        ),
                      ],
                      selected: {_isAdding},
                      onSelectionChanged: (val) {
                        setState(() {
                          _errorMessage = null;
                          _isAdding = val.first;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Quantity Input & Stepper Buttons
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Enter Adjustment Quantity / Weight', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            IconButton.filledTonal(
                              icon: const Icon(Icons.remove),
                              onPressed: () => _addQuickQuantity(isKg ? -0.250 : -1.0),
                              tooltip: 'Decrease',
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _qtyController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: isNegativeBalance ? const Color(0xFFE11D48) : const Color(0xFF0F766E),
                                ),
                                onChanged: (val) {
                                  setState(() => _errorMessage = null);
                                  final q = double.tryParse(val);
                                  if (q != null && q >= 0) {
                                    _currentQty = q;
                                  }
                                },
                                decoration: InputDecoration(
                                  hintText: '0',
                                  border: const OutlineInputBorder(),
                                  suffixText: p.unit.label,
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filledTonal(
                              icon: const Icon(Icons.add),
                              onPressed: () => _addQuickQuantity(isKg ? 0.250 : 1.0),
                              tooltip: 'Increase',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Unit-Aware Quick Add Pills + Custom Pills
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (isKg) ...[
                              _buildQuickPill('+100g', 0.100),
                              _buildQuickPill('+250g', 0.250),
                              _buildQuickPill('+500g', 0.500),
                              _buildQuickPill('+1kg', 1.000),
                            ] else ...[
                              _buildQuickPill('+1', 1.0),
                              _buildQuickPill('+5', 5.0),
                              _buildQuickPill('+10', 10.0),
                              _buildQuickPill('+25', 25.0),
                            ],
                            _buildCustomPillChip(1, _customPill1),
                            _buildCustomPillChip(2, _customPill2),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Reason Chips & Note Input
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Adjustment Reason', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _reasons.map((r) {
                            final isSel = _selectedReason == r;
                            return ChoiceChip(
                              label: Text(r),
                              selected: isSel,
                              onSelected: (_) {
                                setState(() {
                                  _errorMessage = null;
                                  _selectedReason = r;
                                });
                              },
                              selectedColor: const Color(0xFFCCFBF1),
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isSel ? const Color(0xFF0F766E) : Colors.black87,
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _noteController,
                          decoration: const InputDecoration(
                            labelText: 'Additional Remark / Note (Optional)',
                            hintText: 'e.g. Audit variance, Damage during transport',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Compact Red Inline Error Banner
                  if (_errorMessage != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFECDD3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, size: 20, color: Color(0xFFDC2626)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFDC2626)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ),

          // Sticky Bottom Confirm Button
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
                  onPressed: _isSubmitting ? null : _submitAdjustment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isAdding ? const Color(0xFF059669) : const Color(0xFFE11D48),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Icon(_isAdding ? Icons.add_circle_outline : Icons.remove_circle_outline, size: 20),
                  label: Text(
                    _isSubmitting ? 'Confirming Adjustment...' : (_isAdding ? 'Confirm Stock Addition' : 'Confirm Stock Deduction'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickPill(String label, double delta) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
      backgroundColor: const Color(0xFFCCFBF1),
      side: BorderSide.none,
      onPressed: () => _addQuickQuantity(delta),
    );
  }

  Widget _buildCustomPillChip(int slotIndex, double? value) {
    if (value == null) {
      return ActionChip(
        avatar: const Icon(Icons.add_circle_outline, size: 16, color: Color(0xFF1D4ED8)),
        label: Text('+ Custom $slotIndex', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8))),
        backgroundColor: const Color(0xFFDBEAFE),
        side: BorderSide.none,
        onPressed: () => _showCustomPillPrompt(slotIndex, null),
      );
    }

    final formattedVal = widget.product.unit == UnitType.kg
        ? (value >= 1.0 ? '${value.toStringAsFixed(1)}kg' : '${(value * 1000).toInt()}g')
        : (value % 1 == 0 ? '${value.toInt()}' : value.toString());

    return GestureDetector(
      onLongPress: () => _showCustomPillPrompt(slotIndex, value),
      child: Tooltip(
        message: 'Tap to apply. Long-press to edit/clear Custom $slotIndex.',
        child: ActionChip(
          avatar: const Icon(Icons.edit, size: 14, color: Color(0xFF1D4ED8)),
          label: Text('+ $formattedVal', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8))),
          backgroundColor: const Color(0xFFDBEAFE),
          side: const BorderSide(color: Color(0xFF93C5FD)),
          onPressed: () => _addQuickQuantity(value),
        ),
      ),
    );
  }
}
