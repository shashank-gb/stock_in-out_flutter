import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/store_providers.dart';
import 'screens/dashboard_screen.dart';
import 'screens/events_screen.dart';
import 'screens/inventory_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/sync_status_banner.dart';

void main() {
  runApp(const ProviderScope(child: StockInOutApp()));
}

class StockInOutApp extends StatelessWidget {
  const StockInOutApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Stock In&Out',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const MainShell(),
    );
  }
}

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _currentIndex = 0;

  void _navigateToLowStockInventory() {
    setState(() => _currentIndex = 2); // Switch to Stock tab
    ref.read(inventoryFilterProvider.notifier).setShowOnlyLowStock(true);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(syncRefreshProvider);
    final mediaQuery = MediaQuery.of(context);
    final isDesktop = mediaQuery.size.width >= 720;

    final screens = [
      DashboardScreen(
        onNavigateToLowStock: _navigateToLowStockInventory,
      ),
      const EventsScreen(),
      const InventoryScreen(),
    ];

    if (isDesktop) {
      // Desktop / Tablet NavigationRail Layout
      return Scaffold(
        resizeToAvoidBottomInset: false,
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _currentIndex,
              onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
              labelType: NavigationRailLabelType.all,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Icon(Icons.kitchen, size: 32, color: Color(0xFF0F766E)),
              ),
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard, color: Color(0xFF0F766E)),
                  label: Text('Counter'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long, color: Color(0xFF0F766E)),
                  label: Text('Events'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.inventory_2_outlined),
                  selectedIcon: Icon(Icons.inventory_2, color: Color(0xFF0F766E)),
                  label: Text('Stock'),
                ),
              ],
            ),
            const VerticalDivider(thickness: 1, width: 1, color: Color(0xFFE2E8F0)),
            Expanded(
              child: SafeArea(
                top: true,
                bottom: false,
                child: Column(
                  children: [
                    const SyncStatusBanner(),
                    Expanded(
                      child: MediaQuery.removePadding(
                        context: context,
                        removeTop: true,
                        child: screens[_currentIndex],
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

    // Mobile NavigationBar Layout (< 720px)
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          children: [
            const SyncStatusBanner(),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: screens[_currentIndex],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard, color: Color(0xFF0F766E)),
            label: 'Counter',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long, color: Color(0xFF0F766E)),
            label: 'Events',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2, color: Color(0xFF0F766E)),
            label: 'Stock',
          ),
        ],
      ),
    );
  }
}
