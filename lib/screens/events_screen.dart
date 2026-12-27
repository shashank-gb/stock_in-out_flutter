import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/product.dart';
import '../providers/settings_provider.dart';
import '../providers/store_providers.dart';
import '../services/offline_sync_service.dart';
import '../services/pdf_receipt_service.dart';
import '../theme/app_theme.dart';
import 'event_detail_screen.dart';
import 'settings_screen.dart';

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String? _typeFilter; // null = ALL, 'SALE', 'PURCHASE', 'ADJUST'

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _confirmDeleteEvent(TransactionEvent event) {
    bool isDeleting = false;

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
            'Deleting ${event.billNumber} will remove it from history and reverse its stock changes.',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: isDeleting ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isDeleting
                  ? null
                  : () async {
                      setDialogState(() => isDeleting = true);
                      final nav = Navigator.of(ctx);
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await ref.read(eventsNotifierProvider.notifier).deleteEvent(event.id);
                        await ref.read(productsNotifierProvider.notifier).loadProducts();
                        await ref.read(ledgerNotifierProvider.notifier).loadLedger();

                        ref.invalidate(eventsNotifierProvider);
                        ref.invalidate(productsNotifierProvider);
                        ref.invalidate(ledgerNotifierProvider);
                        nav.pop();
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Event ${event.billNumber} deleted and stock reversed.'),
                            backgroundColor: const Color(0xFF0F766E),
                          ),
                        );
                      } catch (e) {
                        setDialogState(() => isDeleting = false);
                        final cleanMsg = e.toString().replaceAll('ApiException: ', '').replaceAll('Exception: ', '');
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Failed to delete event: $cleanMsg'),
                            backgroundColor: const Color(0xFFDC2626),
                          ),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              child: isDeleting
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

  String _getGroupHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final check = DateTime(date.year, date.month, date.day);

    if (check == today) return 'Today';
    if (check == yesterday) return 'Yesterday';
    return DateFormat('dd MMM yyyy').format(date);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && OfflineSyncEngine().isOnline && isDataStale(ref)) {
        ref.read(eventsNotifierProvider.notifier).loadEvents();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(syncRefreshProvider, (_, __) {
      if (mounted && OfflineSyncEngine().isOnline) {
        ref.read(eventsNotifierProvider.notifier).loadEvents();
      }
    });

    final eventsAsync = ref.watch(eventsNotifierProvider);
    final settings = ref.watch(settingsProvider);
    final currencyFormatter = NumberFormat.currency(symbol: '₹', locale: 'en_IN', decimalDigits: 0);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Activity & Bills', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          // History Range Pill Badge in AppBar
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ActionChip(
              avatar: const Icon(Icons.calendar_today_rounded, size: 14, color: Color(0xFF0F766E)),
              label: Text(
                settings.eventHistoryFilter.label,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0F766E)),
              ),
              backgroundColor: const Color(0xFFCCFBF1),
              side: BorderSide.none,
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Sticky Top Search & Filter Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                // Rounded Pill Search Field (28px radius)
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search party, bill #, or product name...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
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
                const SizedBox(height: 10),

                // 3 Filter Pills with Live Item Count Badges
                eventsAsync.when(
                  data: (allEvents) {
                    final windowEvents = allEvents.where((e) => settings.eventHistoryFilter.matches(e.date)).toList();
                    final purchasesCount = windowEvents.where((e) => e.type == LedgerType.purchase).length;
                    final salesCount = windowEvents.where((e) => e.type == LedgerType.sale).length;
                    final adjustsCount = windowEvents.where((e) => e.type == LedgerType.adjustment).length;

                    return Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: Center(child: Text('Purchases ($purchasesCount)')),
                            selected: _typeFilter == 'PURCHASE',
                            selectedColor: const Color(0xFFDBEAFE),
                            labelStyle: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _typeFilter == 'PURCHASE' ? const Color(0xFF1D4ED8) : const Color(0xFF475569),
                            ),
                            onSelected: (selected) {
                              setState(() => _typeFilter = selected ? 'PURCHASE' : null);
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ChoiceChip(
                            label: Center(child: Text('Sales ($salesCount)')),
                            selected: _typeFilter == 'SALE',
                            selectedColor: const Color(0xFFDCFCE7),
                            labelStyle: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _typeFilter == 'SALE' ? const Color(0xFF15803D) : const Color(0xFF475569),
                            ),
                            onSelected: (selected) {
                              setState(() => _typeFilter = selected ? 'SALE' : null);
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ChoiceChip(
                            label: Center(child: Text('Adjust ($adjustsCount)')),
                            selected: _typeFilter == 'ADJUST',
                            selectedColor: const Color(0xFFFEF3C7),
                            labelStyle: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _typeFilter == 'ADJUST' ? const Color(0xFFB45309) : const Color(0xFF475569),
                            ),
                            onSelected: (selected) {
                              setState(() => _typeFilter = selected ? 'ADJUST' : null);
                            },
                          ),
                        ),
                      ],
                    );
                  },
                  loading: () => const SizedBox(),
                  error: (_, __) => const SizedBox(),
                ),
              ],
            ),
          ),

          // Events Chronological Date-Grouped Feed
          Expanded(
            child: eventsAsync.when(
              data: (events) {
                final filtered = events.where((e) {
                  if (!settings.eventHistoryFilter.matches(e.date)) return false;
                  if (_typeFilter == 'SALE' && e.type != LedgerType.sale) return false;
                  if (_typeFilter == 'PURCHASE' && e.type != LedgerType.purchase) return false;
                  if (_typeFilter == 'ADJUST' && e.type != LedgerType.adjustment) return false;

                  final q = _searchController.text.toLowerCase().trim();
                  if (q.isNotEmpty) {
                    final partyMatch = e.partyName?.toLowerCase().contains(q) ?? false;
                    final billMatch = e.billNumber.toLowerCase().contains(q);
                    final noteMatch = e.note?.toLowerCase().contains(q) ?? false;
                    final itemMatch = e.items.any((i) => i.productName.toLowerCase().contains(q));
                    return partyMatch || billMatch || noteMatch || itemMatch;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: const BoxDecoration(
                            color: Color(0xFFF1F5F9),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.receipt_long_outlined, size: 32, color: Color(0xFF94A3B8)),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No bills or activity found in this period.',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Try clearing your search query or expanding the date filter.',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const SettingsScreen()),
                          ),
                          icon: const Icon(Icons.tune_rounded, size: 16),
                          label: const Text('Adjust History Range'),
                        ),
                      ],
                    ),
                  );
                }

                // Group events chronologically by day
                final Map<String, List<TransactionEvent>> groupedEvents = {};
                for (final event in filtered) {
                  final groupKey = _getGroupHeader(event.date);
                  groupedEvents.putIfAbsent(groupKey, () => []).add(event);
                }

                final groupKeys = groupedEvents.keys.toList();

                return RefreshIndicator(
                  color: AppColors.purchaseBlue,
                  onRefresh: () async {
                    OfflineSyncEngine().updateReachability(true, 'Manual Refresh');
                    try {
                      await ref.read(eventsNotifierProvider.notifier).loadEvents(forceRefresh: true);
                    } catch (_) {}
                  },
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: groupKeys.length,
                    itemBuilder: (context, groupIdx) {
                    final dayTitle = groupKeys[groupIdx];
                    final dayEvents = groupedEvents[dayTitle]!;
                    final dayVolume = dayEvents
                        .where((e) => e.type == LedgerType.sale)
                        .fold<double>(0.0, (s, e) => s + e.totalAmount);

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Day Section Header
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 10, left: 4, right: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '$dayTitle (${dayEvents.length})',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF64748B),
                                  letterSpacing: 0.5,
                                ),
                              ),
                              if (dayVolume > 0)
                                Text(
                                  'Sales: ${currencyFormatter.format(dayVolume)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        // Event Cards in Day Group
                        ...dayEvents.map((event) {
                          final isSale = event.type == LedgerType.sale;
                          final isPurchase = event.type == LedgerType.purchase;
                          final isAdjust = event.type == LedgerType.adjustment;

                          final firstItem = event.items.isNotEmpty ? event.items.first : null;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.02),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => EventDetailScreen(event: event)),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Row 1: Direction Avatar + Primary Party/Ref + Tabular Amount
                                    Row(
                                      children: [
                                        // Circular Direction Avatar (42×42px)
                                        Container(
                                          width: 42,
                                          height: 42,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: isSale
                                                ? const Color(0xFFECFDF5)
                                                : (isPurchase ? const Color(0xFFEFF6FF) : const Color(0xFFFFFBEB)),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            isSale
                                                ? Icons.north_east_rounded
                                                : (isPurchase ? Icons.south_west_rounded : Icons.tune_rounded),
                                            size: 20,
                                            color: isSale
                                                ? const Color(0xFF059669)
                                                : (isPurchase ? const Color(0xFF2563EB) : const Color(0xFFD97706)),
                                          ),
                                        ),
                                        const SizedBox(width: 12),

                                        // Center Column: Party Name + Bill Ref
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                isAdjust
                                                    ? 'Inventory Adjustment'
                                                    : (event.partyName != null && event.partyName!.isNotEmpty
                                                        ? event.partyName!
                                                        : (isSale ? 'Walk-in Customer' : 'Supplier Purchase')),
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF0F172A),
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${event.billNumber}  •  ${DateFormat('hh:mm a').format(event.date)}',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Color(0xFF64748B),
                                                  fontFamily: 'monospace',
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),

                                        // Trailing Tabular Amount or Delta
                                        if (isAdjust)
                                          Text(
                                            firstItem != null
                                                ? '${firstItem.quantity >= 0 ? "+" : ""}${firstItem.unit.formatQuantity(firstItem.quantity)}'
                                                : '${event.items.length} items',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w900,
                                              color: firstItem != null && firstItem.quantity >= 0
                                                  ? const Color(0xFF059669)
                                                  : const Color(0xFFE11D48),
                                            ),
                                          )
                                        else
                                          Text(
                                            currencyFormatter.format(event.totalAmount),
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900,
                                              color: isSale ? const Color(0xFF059669) : const Color(0xFF0F172A),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),

                                    // Row 2: Visual Utensil Preview Chips
                                    if (event.items.isNotEmpty)
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          ...event.items.take(2).map((item) {
                                            return Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF8FAFC),
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: const Color(0xFFE2E8F0)),
                                              ),
                                              child: Text(
                                                '${item.productName} × ${item.unit.formatQuantity(item.quantity)}',
                                                style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            );
                                          }),
                                          if (event.items.length > 2)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFCCFBF1),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                '+${event.items.length - 2} more ›',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF0F766E),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    const SizedBox(height: 10),
                                    const Divider(height: 1, color: Color(0xFFF1F5F9)),
                                    const SizedBox(height: 6),

                                    // Row 3: Card Footer Strip
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'View Receipt ›',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0F766E),
                                          ),
                                        ),
                                        Row(
                                          children: [
                                            if (isSale)
                                              IconButton(
                                                icon: const Icon(Icons.share_outlined, size: 18, color: Color(0xFF0F766E)),
                                                visualDensity: VisualDensity.compact,
                                                tooltip: 'Share Estimate PDF',
                                                onPressed: () => PdfReceiptService.shareSaleEstimate(event, settings),
                                              ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                                              visualDensity: VisualDensity.compact,
                                              tooltip: 'Delete',
                                              onPressed: () => _confirmDeleteEvent(event),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    );
                  },
                ),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error: $err')),
          ),
        ),
      ],
    ),
    );
  }
}
