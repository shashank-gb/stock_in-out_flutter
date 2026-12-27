import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/product.dart';
import '../providers/settings_provider.dart';
import '../providers/store_providers.dart';
import '../services/pdf_receipt_service.dart';
import '../widgets/product_identity_card.dart';
import '../widgets/quantity_entry_sheet.dart';
import 'add_product_screen.dart';
import 'product_picker_screen.dart';

class CartItem {
  final Product product;
  double quantity;
  double customUnitPrice;

  CartItem({
    required this.product,
    required this.quantity,
    required this.customUnitPrice,
  });

  double get lineTotal => quantity * customUnitPrice;
}

class CreateTransactionScreen extends ConsumerStatefulWidget {
  final bool initialIsSale;
  final Product? initialProduct;

  const CreateTransactionScreen({
    super.key,
    this.initialIsSale = true,
    this.initialProduct,
  });

  @override
  ConsumerState<CreateTransactionScreen> createState() => _CreateTransactionScreenState();
}

class _CreateTransactionScreenState extends ConsumerState<CreateTransactionScreen> {
  late bool _isSale;
  final TextEditingController _partyController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final List<CartItem> _cart = [];
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _isSale = widget.initialIsSale;
    if (widget.initialProduct != null) {
      if (_isSale && widget.initialProduct!.currentStock <= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${widget.initialProduct!.name} is out of stock'),
                backgroundColor: const Color(0xFFDC2626),
              ),
            );
          }
        });
      } else {
        final item = CartItem(
          product: widget.initialProduct!,
          quantity: 0.0,
          customUnitPrice: _isSale ? widget.initialProduct!.sellingPrice : widget.initialProduct!.costPrice,
        );
        _cart.add(item);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openQuantitySheet(item);
        });
      }
    }
  }

  @override
  void dispose() {
    _partyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  double get _cartGrandTotal => _cart.fold<double>(0.0, (sum, i) => sum + i.lineTotal);

  void _openAddProductScreen() async {
    final Product? newProduct = await Navigator.push<Product>(
      context,
      MaterialPageRoute(builder: (_) => const AddProductScreen()),
    );

    if (newProduct != null) {
      final newItem = CartItem(
        product: newProduct,
        quantity: 0.0,
        customUnitPrice: newProduct.costPrice,
      );

      setState(() {
        _cart.add(newItem);
      });

      _openQuantitySheet(newItem);
    }
  }

  void _openProductPicker() async {
    final selectedProduct = await Navigator.push<Product>(
      context,
      MaterialPageRoute(
        builder: (_) => ProductPickerScreen(
          isPurchase: !_isSale,
          selectedProductIds: _cart.map((c) => c.product.id).toList(),
        ),
      ),
    );

    if (selectedProduct != null) {
      final existingIndex = _cart.indexWhere((c) => c.product.id == selectedProduct.id);
      if (existingIndex >= 0) {
        // Open quantity sheet to update
        _openQuantitySheet(_cart[existingIndex]);
      } else {
        // Add new item with empty quantity (0.0) by default
        final defaultRate = _isSale ? selectedProduct.sellingPrice : selectedProduct.costPrice;

        final newItem = CartItem(
          product: selectedProduct,
          quantity: 0.0,
          customUnitPrice: defaultRate,
        );

        setState(() {
          _cart.add(newItem);
        });

        _openQuantitySheet(newItem);
      }
    }
  }

  void _openQuantitySheet(CartItem item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => QuantityEntryBottomSheet(
        product: item.product,
        initialQuantity: item.quantity,
        initialRate: item.customUnitPrice,
        isSale: _isSale,
        onConfirm: (qty, rate) {
          setState(() {
            item.quantity = qty;
            item.customUnitPrice = rate;
          });
        },
      ),
    );
  }

  Future<void> _completeCheckout() async {
    if (_isSubmitting) return;

    if (_cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cart is empty. Please select products first.')),
      );
      return;
    }

    // Quantity validation for all line items
    for (final item in _cart) {
      if (item.quantity <= 0.0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Enter quantity / weight for ${item.product.name}'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
        return;
      }
    }

    // Client-side stock check for Sales
    if (_isSale) {
      for (final item in _cart) {
        if (item.quantity > item.product.currentStock) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Stock exceeded for ${item.product.name} (only ${item.product.formattedStock} available)'),
              backgroundColor: const Color(0xFFDC2626),
            ),
          );
          return;
        }
      }
    }

    setState(() => _isSubmitting = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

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
      type: _isSale ? 'SALE' : 'PURCHASE',
      partyName: _partyController.text.trim().isEmpty ? null : _partyController.text.trim(),
      note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
      items: reqItems,
    );

    try {
      await ref.read(productsNotifierProvider.notifier).executeTransaction(request);
      await ref.read(eventsNotifierProvider.notifier).loadEvents();
      await ref.read(ledgerNotifierProvider.notifier).loadLedger();

      ref.invalidate(eventsNotifierProvider);
      ref.invalidate(productsNotifierProvider);
      ref.invalidate(ledgerNotifierProvider);

      if (mounted) {
        navigator.pop(true);
        if (_isSale) {
          final settings = ref.read(settingsProvider);
          final now = DateTime.now();
          final dateSeq = '${now.year}${now.month.toString().padLeft(2, "0")}${now.day.toString().padLeft(2, "0")}-1';

          final saleEvent = TransactionEvent(
            id: 'created_evt',
            billNumber: dateSeq,
            type: LedgerType.sale,
            partyName: request.partyName,
            date: now,
            note: request.note,
            totalAmount: _cartGrandTotal,
            items: _cart
                .map((c) => TransactionEventItem(
                      productId: c.product.id,
                      productName: c.product.name,
                      quantity: c.quantity,
                      unit: c.product.unit,
                      unitPrice: c.customUnitPrice,
                      lineTotal: c.lineTotal,
                    ))
                .toList(),
          );

          messenger.showSnackBar(
            SnackBar(
              content: Text('Sale recorded! Total: ₹${NumberFormat('#,##0').format(_cartGrandTotal)}'),
              backgroundColor: const Color(0xFF15803D),
              duration: const Duration(seconds: 6),
              action: SnackBarAction(
                label: 'Share PDF',
                textColor: Colors.white,
                onPressed: () => PdfReceiptService.shareSaleEstimate(saleEvent, settings),
              ),
            ),
          );
        } else {
          messenger.showSnackBar(
            SnackBar(
              content: Text('Purchase transaction recorded successfully! Total: ₹${NumberFormat('#,##0').format(_cartGrandTotal)}'),
              backgroundColor: const Color(0xFF1D4ED8),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        final cleanMsg = e.toString().replaceAll('ApiException: ', '').replaceAll('Exception: ', '');
        messenger.showSnackBar(
          SnackBar(
            content: Text('Transaction failed: $cleanMsg'),
            backgroundColor: const Color(0xFFDC2626),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = NumberFormat.currency(symbol: '₹', locale: 'en_IN', decimalDigits: 0);
    final actionColor = _isSale ? const Color(0xFF15803D) : const Color(0xFF1D4ED8);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          _isSale ? 'New Sale' : 'New Purchase',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          if (!_isSale)
            IconButton(
              icon: const Icon(Icons.add_box_outlined),
              tooltip: 'New Product',
              onPressed: _openAddProductScreen,
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Mode Switcher (SALE vs PURCHASE)
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment<bool>(
                          value: true,
                          label: Text('SALE'),
                          icon: Icon(Icons.shopping_bag_outlined),
                        ),
                        ButtonSegment<bool>(
                          value: false,
                          label: Text('PURCHASE'),
                          icon: Icon(Icons.add_shopping_cart),
                        ),
                      ],
                      selected: {_isSale},
                      onSelectionChanged: (val) {
                        setState(() {
                          _isSale = val.first;
                          _cart.clear(); // Reset cart on mode switch
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Metadata Card (Party Name & Notes)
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
                        TextField(
                          controller: _partyController,
                          decoration: InputDecoration(
                            labelText: _isSale ? 'Customer / Party Name (Optional)' : 'Supplier Name (Optional)',
                            hintText: _isSale ? 'e.g. Ramesh Traders' : 'e.g. Harihar Brass Foundry',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _noteController,
                          decoration: const InputDecoration(
                            labelText: 'Notes / Payment Reference (Optional)',
                            hintText: 'e.g. Cash, UPI, Bill Ref #',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Cart Header & Add Product Full-Width Button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Line Items (${_cart.length})',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _openProductPicker,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: actionColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                      label: const Text('+ Select Product from Catalog', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Cart Line Items List
                  if (_cart.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.add_shopping_cart_outlined, size: 40, color: Colors.grey.shade400),
                          const SizedBox(height: 10),
                          const Text(
                            'No items added yet.',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            !_isSale
                                ? 'Tap "+ Select Product" or "+ New Product" above.'
                                : 'Tap "+ Select Product" above to add items to this bill.',
                            style: const TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  else
                    Column(
                      children: _cart.map((item) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ProductIdentityCard(
                                product: item.product,
                                isPurchase: !_isSale,
                                showPrice: false,
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
                                  onPressed: () {
                                    setState(() {
                                      _cart.removeWhere((c) => c.product.id == item.product.id);
                                    });
                                  },
                                ),
                              ),
                              const Divider(height: 1),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  InkWell(
                                    onTap: () => _openQuantitySheet(item),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: item.quantity <= 0.0 ? const Color(0xFFFFF1F2) : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: item.quantity <= 0.0 ? const Color(0xFFFECDD3) : const Color(0xFFCBD5E1),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Text(
                                            item.quantity <= 0.0
                                                ? 'Tap to enter Qty'
                                                : 'Qty: ${item.product.unit.formatQuantity(item.quantity)}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: item.quantity <= 0.0 ? const Color(0xFFDC2626) : Colors.black87,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Icon(
                                            Icons.edit_note,
                                            size: 16,
                                            color: item.quantity <= 0.0 ? const Color(0xFFDC2626) : const Color(0xFF0F766E),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '@ ${currencyFormatter.format(item.customUnitPrice)} / ${item.product.unit.label}',
                                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                                      ),
                                      Text(
                                        currencyFormatter.format(item.lineTotal),
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                          color: actionColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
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

          // Sticky Bottom Checkout Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Total (${_cart.length} items)',
                        style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        currencyFormatter.format(_cartGrandTotal),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: actionColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _isSubmitting ? null : _completeCheckout,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: actionColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : Icon(_isSale ? Icons.check_circle_outline : Icons.add_shopping_cart, size: 20),
                        label: Text(
                          _isSubmitting
                              ? 'Processing...'
                              : (_isSale ? 'Complete Sale' : 'Complete Purchase'),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
