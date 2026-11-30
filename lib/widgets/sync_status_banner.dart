import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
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
    OfflineSyncEngine().onSyncCompleted = () {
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
                            final isFailed = op.status == 'failed';
                            final isSyncing = op.status == 'syncing';

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isFailed
                                    ? const Color(0xFFFFF1F2)
                                    : (isSyncing ? const Color(0xFFEFF6FF) : Colors.white),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isFailed
                                      ? const Color(0xFFFECDD3)
                                      : (isSyncing ? const Color(0xFFBFDBFE) : Colors.grey.shade300),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isFailed
                                        ? Icons.error_outline
                                        : (isSyncing ? Icons.sync : Icons.schedule),
                                    color: isFailed
                                        ? const Color(0xFFDC2626)
                                        : (isSyncing ? const Color(0xFF1D4ED8) : Colors.grey),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${op.type} (${op.method})',
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          DateFormat('dd MMM hh:mm a').format(op.createdAt),
                                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                                        ),
                                        if (isFailed && op.errorMessage != null)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 4),
                                            child: Text(
                                              'Error: ${op.errorMessage}',
                                              style: const TextStyle(fontSize: 11, color: Color(0xFFDC2626), fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                    onPressed: () async {
                                      await OfflineSyncEngine().discardOperation(op.opId);
                                      await _refreshStatus();
                                      setSheetState(() {});
                                    },
                                  ),
                                ],
                              ),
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
    if (_isOnline && _queue.isEmpty) {
      return const SizedBox.shrink(); // Clean hidden UI when online & fully synced
    }

    final pendingCount = _queue.where((o) => o.status == 'pending' || o.status == 'syncing').length;
    final failedCount = _queue.where((o) => o.status == 'failed').length;

    Color bgColor = AppColors.warningAmberSoft;
    Color fgColor = AppColors.warningAmber;
    IconData icon = Icons.cloud_off;
    String title = 'Offline Mode • $pendingCount pending';

    if (_isOnline) {
      if (failedCount > 0) {
        bgColor = AppColors.dangerRoseSoft;
        fgColor = AppColors.dangerRose;
        icon = Icons.warning_amber_rounded;
        title = '$failedCount item(s) need attention';
      } else if (_isSyncing) {
        bgColor = AppColors.purchaseBlueSoft;
        fgColor = AppColors.purchaseBlue;
        icon = Icons.sync;
        title = 'Syncing $pendingCount item(s)...';
      } else {
        bgColor = AppColors.purchaseBlueSoft;
        fgColor = AppColors.purchaseBlue;
        icon = Icons.cloud_upload_outlined;
        title = '$pendingCount item(s) pending sync';
      }
    }

    return InkWell(
      onTap: _showQueueSheet,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: bgColor,
        child: Row(
          children: [
            Icon(icon, size: 18, color: fgColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: fgColor),
              ),
            ),
            if (_isOnline && !_isSyncing)
              TextButton(
                onPressed: () async {
                  await OfflineSyncEngine().syncPendingOperations(_getDio());
                  await _refreshStatus();
                },
                style: TextButton.styleFrom(
                  foregroundColor: fgColor,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
                child: const Text('Sync Now', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 18, color: fgColor),
          ],
        ),
      ),
    );
  }
}
