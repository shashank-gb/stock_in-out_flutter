import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/store_providers.dart';
import '../services/offline_sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/agent_chat_sheet.dart';
import '../widgets/product_identity_card.dart';
import 'create_transaction_screen.dart';
import 'product_detail_screen.dart';
import 'settings_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  final VoidCallback onNavigateToLowStock;

  const DashboardScreen({
    super.key,
    required this.onNavigateToLowStock,
  });

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && OfflineSyncEngine().isOnline && isDataStale(ref)) {
        ref.read(productsNotifierProvider.notifier).loadProducts();
        ref.read(eventsNotifierProvider.notifier).loadEvents();
        ref.read(ledgerNotifierProvider.notifier).loadLedger();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(syncRefreshProvider, (_, __) {
      if (mounted && OfflineSyncEngine().isOnline) {
        ref.read(productsNotifierProvider.notifier).loadProducts();
        ref.read(eventsNotifierProvider.notifier).loadEvents();
        ref.read(ledgerNotifierProvider.notifier).loadLedger();
      }
    });

    final productsAsync = ref.watch(productsNotifierProvider);
    final dailySummary = ref.watch(dailySummaryProvider);
    final currencyFormatter = NumberFormat.currency(symbol: '₹', locale: 'en_IN', decimalDigits: 0);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.kitchen, color: AppColors.brandTeal),
            SizedBox(width: 8),
            Text('Stock In&Out', style: AppTextStyles.pageTitle),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'App Settings',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
          // Ask AI Button in AppBar
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ActionChip(
              avatar: const Icon(Icons.auto_awesome, size: 16, color: AppColors.brandTeal),
              label: const Text('Ask AI', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.brandTeal)),
              backgroundColor: const Color(0xFFCCFBF1),
              side: BorderSide.none,
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  builder: (_) => const AgentChatSheet(),
                );
              },
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.purchaseBlue,
        onRefresh: () async {
          OfflineSyncEngine().updateReachability(true, 'Manual Refresh');
          try {
            await ref.read(productsNotifierProvider.notifier).loadProducts(forceRefresh: true);
            await ref.read(eventsNotifierProvider.notifier).loadEvents(forceRefresh: true);
            await ref.read(ledgerNotifierProvider.notifier).loadLedger(forceRefresh: true);
          } catch (_) {}
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppDimens.screenPaddingH),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Balanced 2-Button Row (Sales & Purchase)
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const CreateTransactionScreen(initialIsSale: true)),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.saleEmerald,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.north_east_rounded, size: 20),
                        label: const Text('Sales', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const CreateTransactionScreen(initialIsSale: false)),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.purchaseBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.south_west_rounded, size: 20),
                        label: const Text('Purchase', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Bento 2x2 KPI Grid
              productsAsync.when(
                data: (products) {
                  final todaySales = dailySummary.todaySales;
                  final todayPurchases = dailySummary.todayPurchases;
                  final totalValuation = products.fold<double>(0.0, (sum, p) => sum + p.stockValuation);
                  final lowStockProducts = products.where((p) => p.isLowStock).toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Bento Row 1
                      Row(
                        children: [
                          _buildBentoKpiCard(
                            title: "TODAY'S SALES",
                            value: currencyFormatter.format(todaySales),
                            icon: Icons.payments_outlined,
                            iconColor: AppColors.saleEmerald,
                            iconBg: AppColors.saleEmeraldSoft,
                          ),
                          const SizedBox(width: 12),
                          _buildBentoKpiCard(
                            title: "TODAY'S PURCHASES",
                            value: currencyFormatter.format(todayPurchases),
                            icon: Icons.archive_outlined,
                            iconColor: AppColors.purchaseBlue,
                            iconBg: AppColors.purchaseBlueSoft,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Bento Row 2
                      Row(
                        children: [
                          _buildBentoKpiCard(
                            title: "LOW STOCK ALERTS",
                            value: '${lowStockProducts.length} Items',
                            icon: Icons.warning_amber_rounded,
                            iconColor: AppColors.dangerRose,
                            iconBg: AppColors.dangerRoseSoft,
                          ),
                          const SizedBox(width: 12),
                          _buildBentoKpiCard(
                            title: "TOTAL VALUATION",
                            value: currencyFormatter.format(totalValuation),
                            icon: Icons.inventory_2_outlined,
                            iconColor: AppColors.brandTeal,
                            iconBg: const Color(0xFFCCFBF1),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Low Stock Alert Feed Section
                      if (lowStockProducts.isNotEmpty) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.warning_amber_rounded, color: AppColors.dangerRose, size: 18),
                                const SizedBox(width: 6),
                                Text(
                                  'Low Stock Attention (${lowStockProducts.length})',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
                                ),
                              ],
                            ),
                            TextButton(
                              onPressed: widget.onNavigateToLowStock,
                              child: const Text('View All in Stock ›', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Column(
                          children: lowStockProducts.take(3).map((p) {
                            return ProductIdentityCard(
                              product: p,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => ProductDetailScreen(product: p)),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => const SizedBox(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBentoKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimens.cardRadius),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: iconColor, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: AppTextStyles.sectionHeader.copyWith(fontSize: 10),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: AppTextStyles.tabularValue.copyWith(fontSize: 16, color: iconColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
