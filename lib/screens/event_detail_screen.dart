import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/product.dart';
import '../providers/settings_provider.dart';
import '../providers/store_providers.dart';
import '../services/pdf_receipt_service.dart';

class EventDetailScreen extends ConsumerStatefulWidget {
  final TransactionEvent event;

  const EventDetailScreen({
    super.key,
    required this.event,
  });

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  bool _isDeleting = false;

  void _confirmDeleteEvent() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.info_outline, color: Color(0xFF0F766E)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Delete Transaction?',
                  style: TextStyle(fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: Text(
            'Deleting ${widget.event.billNumber} will remove it from history and reverse its stock changes.',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: _isDeleting ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: _isDeleting
                  ? null
                  : () async {
                      setDialogState(() => _isDeleting = true);
                      setState(() => _isDeleting = true);

                      final nav = Navigator.of(ctx);
                      final rootNav = Navigator.of(context);
                      final messenger = ScaffoldMessenger.of(context);

                      try {
                        await ref.read(eventsNotifierProvider.notifier).deleteEvent(widget.event.id);
                        await ref.read(productsNotifierProvider.notifier).loadProducts();
                        await ref.read(ledgerNotifierProvider.notifier).loadLedger();

                        ref.invalidate(eventsNotifierProvider);
                        ref.invalidate(productsNotifierProvider);
                        ref.invalidate(ledgerNotifierProvider);

                        if (mounted) {
                          nav.pop(); // Close dialog
                          rootNav.pop(); // Pop back to Events list
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('Event ${widget.event.billNumber} deleted and stock reversed.'),
                              backgroundColor: const Color(0xFF0F766E),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() => _isDeleting = false);
                        if (mounted) {
                          setState(() => _isDeleting = false);
                          final cleanMsg = e.toString().replaceAll('ApiException: ', '').replaceAll('Exception: ', '');
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('Failed to delete event: $cleanMsg'),
                              backgroundColor: const Color(0xFFDC2626),
                            ),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              child: _isDeleting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Delete Event'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashedDivider() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.maxWidth;
        const dashWidth = 5.0;
        const dashHeight = 1.0;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
          children: List.generate(dashCount, (_) {
            return const SizedBox(
              width: dashWidth,
              height: dashHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Color(0xFFCBD5E1)),
              ),
            );
          }),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = NumberFormat.currency(symbol: '₹', locale: 'en_IN', decimalDigits: 0);
    final settings = ref.watch(settingsProvider);
    final event = widget.event;

    final isSale = event.type == LedgerType.sale;
    final isPurchase = event.type == LedgerType.purchase;
    final isAdjust = event.type == LedgerType.adjustment;

    final accentColor = isSale
        ? const Color(0xFF059669)
        : (isPurchase ? const Color(0xFF2563EB) : const Color(0xFFD97706));
    final bannerTitle = isSale
        ? 'ESTIMATE / SALE VOUCHER'
        : (isPurchase ? 'PURCHASE INWARD' : 'STOCK ADJUSTMENT');

    final firstItem = event.items.isNotEmpty ? event.items.first : null;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9), // Soft neutral slate canvas
      appBar: AppBar(
        backgroundColor: const Color(0xFFF1F5F9),
        title: Text(
          isAdjust ? 'Adjustment Details' : 'Bill Details',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
            tooltip: 'Delete Record',
            onPressed: _isDeleting ? null : _confirmDeleteEvent,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Color-Coded Accent Strip & Banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: accentColor.withOpacity(0.08),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                        border: Border(bottom: BorderSide(color: accentColor.withOpacity(0.2))),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSale
                                ? Icons.receipt_long
                                : (isPurchase ? Icons.add_shopping_cart : Icons.tune),
                            size: 18,
                            color: accentColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            bannerTitle,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: accentColor,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Centered Hero Amount / Delta Callout
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                      child: Column(
                        children: [
                          if (!isAdjust) ...[
                            Text(
                              currencyFormatter.format(event.totalAmount),
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                color: isSale ? const Color(0xFF059669) : const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Total Amount',
                              style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                            ),
                          ] else ...[
                            Text(
                              firstItem != null
                                  ? '${firstItem.quantity >= 0 ? "+" : ""}${firstItem.unit.formatQuantity(firstItem.quantity)}'
                                  : '0',
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                color: firstItem != null && firstItem.quantity >= 0
                                    ? const Color(0xFF059669)
                                    : const Color(0xFFDC2626),
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Inventory Correction',
                              style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Custom Dashed Divider
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _buildDashedDivider(),
                    ),
                    const SizedBox(height: 16),

                    // 2-Column Metadata Grid
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _buildMetaEntry(
                                  'Voucher / Ref No',
                                  event.billNumber,
                                  isMonospace: true,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildMetaEntry(
                                  'Date & Time',
                                  DateFormat('dd MMM yyyy • hh:mm a').format(event.date),
                                ),
                              ),
                            ],
                          ),
                          if (!isAdjust && event.partyName != null && event.partyName!.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _buildMetaEntry(
                              isSale ? 'Customer Name' : 'Supplier Name',
                              event.partyName!,
                            ),
                          ],
                          if (event.note != null && event.note!.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.notes, size: 16, color: Color(0xFF64748B)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      event.note!,
                                      style: const TextStyle(fontSize: 12, color: Color(0xFF334155)),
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

                    // Custom Dashed Divider
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _buildDashedDivider(),
                    ),
                    const SizedBox(height: 16),

                    // Itemized Breakdown Table
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ITEMIZED BREAKDOWN (${event.items.length})',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 12),

                          if (event.items.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(child: Text('No line items recorded.', style: TextStyle(color: Colors.grey))),
                            )
                          else
                            Column(
                              children: List.generate(event.items.length, (idx) {
                                final item = event.items[idx];
                                return Column(
                                  children: [
                                    if (idx > 0) const Divider(height: 16, color: Color(0xFFE2E8F0)),
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.productName,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF0F172A),
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                isAdjust
                                                    ? (event.note != null && event.note!.isNotEmpty
                                                        ? event.note!
                                                        : 'Manual Adjustment')
                                                    : '${item.unit.formatQuantity(item.quantity)} × ${currencyFormatter.format(item.unitPrice)}',
                                                style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        if (isAdjust)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: item.quantity >= 0 ? const Color(0xFFDCFCE7) : const Color(0xFFFFF1F2),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: item.quantity >= 0 ? const Color(0xFF86EFAC) : const Color(0xFFFECDD3),
                                              ),
                                            ),
                                            child: Text(
                                              '${item.quantity >= 0 ? "+" : ""}${item.unit.formatQuantity(item.quantity)}',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w900,
                                                color: item.quantity >= 0 ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                                              ),
                                            ),
                                          )
                                        else
                                          Text(
                                            currencyFormatter.format(item.lineTotal),
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w900,
                                              color: isSale ? const Color(0xFF059669) : const Color(0xFF0F172A),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                );
                              }),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Receipt Card Footer Summary
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _buildDashedDivider(),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total Items (${event.items.length})',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                          ),
                          Text(
                            isAdjust
                                ? (firstItem != null ? '${firstItem.quantity >= 0 ? "+" : ""}${firstItem.unit.formatQuantity(firstItem.quantity)}' : '0')
                                : 'Grand Total: ${currencyFormatter.format(event.totalAmount)}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: isAdjust
                                  ? (firstItem != null && firstItem.quantity >= 0 ? const Color(0xFF059669) : const Color(0xFFDC2626))
                                  : (isSale ? const Color(0xFF059669) : const Color(0xFF0F172A)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Sticky Bottom Action Bar (Sales Only)
          if (isSale)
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
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () => PdfReceiptService.shareSaleEstimate(event, settings),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.share_outlined, size: 20),
                    label: const Text(
                      'Share Estimate PDF on WhatsApp',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMetaEntry(String label, String value, {bool isMonospace = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0F172A),
            fontFamily: isMonospace ? 'monospace' : null,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
