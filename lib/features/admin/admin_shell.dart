import 'package:flutter/material.dart';
import '../../state/app_controller.dart';
import 'admin_dashboard_tab.dart';
import 'admin_demand_tab.dart';
import 'admin_products_tab.dart';
import 'admin_ops_tab.dart';
import 'admin_offers_settings_tab.dart';

class AdminShell extends StatefulWidget {
  final AppController app;

  const AdminShell({super.key, required this.app});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;
  int _refreshTick = 0;

  void _refresh() => setState(() => _refreshTick++);

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 760;

    final tabs = [
      AdminDashboardTab(key: ValueKey('dash_$_refreshTick'), app: widget.app),
      AdminDemandTab(key: ValueKey('dem_$_refreshTick'), app: widget.app),
      AdminProductsTab(key: ValueKey('prod_$_refreshTick'), app: widget.app),
      AdminOpsTab(key: ValueKey('ops_$_refreshTick'), app: widget.app),
      AdminOffersSettingsTab(key: ValueKey('off_$_refreshTick'), app: widget.app),
    ];

    const destinations = [
      (Icons.dashboard_outlined, Icons.dashboard, 'Status'),
      (Icons.inventory_2_outlined, Icons.inventory_2, 'Demand'),
      (Icons.local_drink_outlined, Icons.local_drink, 'Products'),
      (Icons.people_outline, Icons.people, 'Ops'),
      (Icons.tune_outlined, Icons.tune, 'Offers'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFF0F3D2E),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFC9A24D), width: 1.2),
              ),
              child: const Icon(Icons.water_drop_rounded, color: Color(0xFFC9A24D), size: 16),
            ),
            const SizedBox(width: 10),
            const Text('Daily Dairy Admin'),
          ],
        ),
        actions: [
          IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: _refresh),
          IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout), onPressed: widget.app.logout),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  labelType: NavigationRailLabelType.all,
                  destinations: destinations
                      .map((d) => NavigationRailDestination(
                            icon: Icon(d.$1),
                            selectedIcon: Icon(d.$2),
                            label: Text(d.$3),
                          ))
                      .toList(),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: IndexedStack(index: _index, children: tabs)),
              ],
            )
          : IndexedStack(index: _index, children: tabs),
      bottomNavigationBar: isWide
          ? null
          : Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFE2DAC9), width: 1.1)),
              ),
              child: NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: (i) => setState(() => _index = i),
                destinations: destinations
                    .map((d) => NavigationDestination(
                          icon: Icon(d.$1),
                          selectedIcon: Icon(d.$2),
                          label: d.$3,
                        ))
                    .toList(),
              ),
            ),
    );
  }
}
