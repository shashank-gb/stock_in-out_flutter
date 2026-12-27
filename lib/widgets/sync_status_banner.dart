import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/product.dart';
import '../providers/store_providers.dart';
import '../repositories/store_repository.dart';
import '../services/offline_sync_service.dart';
import '../theme/app_theme.dart';

class SyncStatusBanner extends ConsumerStatefulWidget {
  const SyncStatusBanner({super.key});

  @override
  ConsumerState<SyncStatusBanner> createState() => _SyncStatusBannerState();
}

class _SyncStatusBannerState extends ConsumerState<SyncStatusBanner> {
  bool _isOnline = true;
  List<SyncOperation> _queue = [];
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
    final engine = OfflineSyncEngine();
    engine.onSyncCompleted = () {
      if (mounted) _refreshStatus();
    };
    engine.onReachabilityChanged = () {
      if (mounted) _refreshStatus();
    };
  }

  Future<void> _refreshStatus() async {
    final engine = OfflineSyncEngine();
    final online = await engine.checkOnline();
    final queue = await engine.getQueue();

    if (mounted) {
      setState(() {
        _isOnline = online;
        _queue = queue;
        _isSyncing = engine.isSyncing;
      });
    }
  }

  Dio _getDio() {
    final repo = ref.read(repositoryProvider);
    if (repo is ApiStoreRepository) {
      return repo.dio;
    }
    return Dio();
  }

  Widget _buildQueueCard(SyncOperation op, VoidCallback onDiscard) {
    final isFailed = op.status == 'failed';
    final isSyncing = op.status == 'syncing';
    final payload = op.payload;
    final currencyFormatter = NumberFormat.currency(symbol: '₹', locale: 'en_IN', decimalDigits: 0);

    IconData icon;
    Color iconBg;
    Color iconFg;
    String title;
    String subtitle;
    String? rightBadgeText;
    Color? rightBadgeColor;

    if (op.type == 'CREATE_TRANSACTION') {
      final typeStr = (payload['type'] as String? ?? 'SALE').toUpperCase();
      final isSale = typeStr == 'SALE';
      final party = payload['partyName'] as String? ?? payload['party_name'] as String? ?? (isSale ? 'Walk-in Customer' : 'Supplier Purchase');
      final List rawItems = payload['items'] as List? ?? [];
      double total = 0.0;
      final List<String> itemSummaries = [];

      for (final item in rawItems) {
        if (item is Map) {
          final pName = item['productName'] as String? ?? item['product_name'] as String? ?? 'Utensil Item';
          final qty = (item['quantity'] as num? ?? 0.0).toDouble();
          final price = (item['unitPrice'] as num? ?? item['unit_price'] as num? ?? 0.0).toDouble();
          final unitStr = item['unit']?.toString() ?? 'Pcs';
          total += (qty * price);
          itemSummaries.add('$pName × ${formatQty(qty)} $unitStr');
        }
      }

      icon = isSale ? Icons.north_east_rounded : Icons.south_west_rounded;
      iconBg = isSale ? const Color(0xFFECFDF5) : const Color(0xFFEFF6FF);
      iconFg = isSale ? const Color(0xFF059669) : const Color(0xFF2563EB);
      title = isSale ? 'Sale Bill ($party)' : 'Purchase Inward ($party)';
      subtitle = itemSummaries.isNotEmpty ? itemSummaries.take(2).join(', ') : 'Transaction';
      rightBadgeText = currencyFormatter.format(total);
      rightBadgeColor = isSale ? const Color(0xFF059669) : const Color(0xFF0F172A);
    } else if (op.type == 'ADJUST_STOCK') {
      final delta = (payload['delta'] as num? ?? 0.0).toDouble();
      final reason = payload['reason'] as String? ?? 'Adjustment';
      icon = Icons.tune_rounded;
      iconBg = const Color(0xFFFFFBEB);
      iconFg = const Color(0xFFD97706);
      title = 'Stock Adjustment';
      subtitle = 'Reason: $reason';
      rightBadgeText = '${delta >= 0 ? "+" : ""}${formatQty(delta)}';
      rightBadgeColor = delta >= 0 ? const Color(0xFF059669) : const Color(0xFFDC2626);
    } else if (op.type == 'CREATE_PRODUCT' || op.type == 'UPDATE_PRODUCT') {
      final isCreate = op.type == 'CREATE_PRODUCT';
      final name = payload['name'] as String? ?? 'Product';
      final material = payload['material'] as String? ?? '';
      final brand = payload['brand'] as String? ?? '';
      final price = (payload['sellingPrice'] as num? ?? payload['selling_price'] as num? ?? 0.0).toDouble();

      icon = isCreate ? Icons.add_box_rounded : Icons.edit_note_rounded;
      iconBg = const Color(0xFFEFF6FF);
      iconFg = const Color(0xFF2563EB);
      title = isCreate ? 'New Catalog Item ($name)' : 'Product Update ($name)';
      subtitle = '$brand • $material';
      rightBadgeText = currencyFormatter.format(price);
      rightBadgeColor = const Color(0xFF0F172A);
    } else if (op.type == 'DELETE_TRANSACTION') {
      icon = Icons.delete_outline_rounded;
      iconBg = const Color(0xFFFFF1F2);
      iconFg = const Color(0xFFDC2626);
      title = 'Delete Transaction';
      subtitle = 'ID / Ref: ${op.endpoint.split("/").last}';
      rightBadgeText = 'Delete';
      rightBadgeColor = const Color(0xFFDC2626);
    } else {
      icon = Icons.sync_rounded;
      iconBg = const Color(0xFFF1F5F9);
      iconFg = const Color(0xFF475569);
      title = op.type;
      subtitle = op.endpoint;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isFailed ? const Color(0xFFFFF1F2) : (isSyncing ? const Color(0xFFEFF6FF) : Colors.white),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isFailed ? const Color(0xFFFECDD3) : (isSyncing ? const Color(0xFFBFDBFE) : const Color(0xFFE2E8F0)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
                child: Icon(icon, size: 18, color: iconFg),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(subtitle, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              if (rightBadgeText != null) ...[
                const SizedBox(width: 8),
                Text(
                  rightBadgeText,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: rightBadgeColor),
                ),
              ],
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFFDC2626)),
                onPressed: onDiscard,
              ),
            ],
          ),
          if (isFailed && op.errorMessage != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Sync Error: ${op.errorMessage}',
                style: const TextStyle(fontSize: 11, color: Color(0xFFDC2626), fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showQueueSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final failed = _queue.where((o) => o.status == 'failed').toList();

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.8,
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _isOnline ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                          color: _isOnline ? const Color(0xFF0F766E) : const Color(0xFFB45309),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _isOnline ? 'Sync Queue Manager' : 'Offline Pending Queue',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Actions Bar
                Row(
                  children: [
                    if (_isOnline)
                      ElevatedButton.icon(
                        onPressed: _isSyncing
                            ? null
                            : () async {
                                setSheetState(() => _isSyncing = true);
                                await OfflineSyncEngine().syncPendingOperations(_getDio());
                                await _refreshStatus();
                                setSheetState(() => _isSyncing = false);
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F766E),
                          foregroundColor: Colors.white,
                        ),
                        icon: _isSyncing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Icon(Icons.sync, size: 18),
                        label: const Text('Sync Now'),
                      ),
                    if (failed.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await OfflineSyncEngine().retryFailedOperations(_getDio());
                          await _refreshStatus();
                          setSheetState(() {});
                        },
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Retry Failed'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),

                // Queue Items List
                Expanded(
                  child: _queue.isEmpty
                      ? const Center(
                          child: Text('All operations are synced with the server.', style: TextStyle(color: Colors.grey)),
                        )
                      : ListView.builder(
                          itemCount: _queue.length,
                          itemBuilder: (context, idx) {
                            final op = _queue[idx];
                            return _buildQueueCard(
                              op,
                              () async {
                                await OfflineSyncEngine().discardOperation(op.opId);
                                await _refreshStatus();
                                setSheetState(() {});
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount = _queue.where((o) => o.status == 'pending' || o.status == 'syncing').length;
    final failedCount = _queue.where((o) => o.status == 'failed').length;

    if (_isOnline && pendingCount == 0 && failedCount == 0) {
      return const SizedBox.shrink(); // Collapsed when online & synced
    }

    Color bgColor;
    Color fgColor;
    IconData icon;
    String title;

    if (!_isOnline) {
      if (pendingCount > 0) {
        bgColor = AppColors.warningAmberSoft;
        fgColor = AppColors.warningAmber;
        icon = Icons.cloud_off_rounded;
        title = 'Offline • $pendingCount event(s) saved locally';
      } else {
        bgColor = const Color(0xFFF1F5F9);
        fgColor = AppColors.inkSecondary;
        icon = Icons.wifi_off_rounded;
        title = 'Offline mode — changes will be saved locally';
      }
    } else {
      if (failedCount > 0) {
        bgColor = AppColors.dangerRoseSoft;
        fgColor = AppColors.dangerRose;
        icon = Icons.warning_amber_rounded;
        title = '$failedCount item(s) need attention';
      } else {
        bgColor = AppColors.purchaseBlueSoft;
        fgColor = AppColors.purchaseBlue;
        icon = _isSyncing ? Icons.sync_rounded : Icons.cloud_upload_outlined;
        title = _isSyncing ? 'Syncing $pendingCount event(s)...' : '$pendingCount event(s) ready to sync';
      }
    }

    return Material(
      color: bgColor,
      child: InkWell(
        onTap: _showQueueSheet,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border, width: 1.0)),
          ),
          child: Row(
            children: [
              if (_isSyncing)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(color: fgColor, strokeWidth: 2),
                )
              else
                Icon(icon, size: 16, color: fgColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.badgeLabel.copyWith(color: fgColor, fontSize: 12),
                ),
              ),
              if (!_isSyncing && pendingCount > 0)
                TextButton(
                  onPressed: () async {
                    await OfflineSyncEngine().syncPendingOperations(_getDio());
                    await _refreshStatus();
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: fgColor,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                  ),
                  child: const Text('Sync Now', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, size: 18, color: fgColor),
            ],
          ),
        ),
      ),
    );
  }
}
