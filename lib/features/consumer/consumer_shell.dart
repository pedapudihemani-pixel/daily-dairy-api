import 'package:flutter/material.dart';
import '../../state/app_controller.dart';
import '../../widgets/confirm_logout_dialog.dart';
import '../../widgets/royal_background.dart';
import 'consumer_home_tab.dart';
import 'consumer_catalogue_tab.dart';
import 'consumer_calendar_tab.dart';
import 'consumer_wallet_tab.dart';

class ConsumerShell extends StatefulWidget {
  final AppController app;

  const ConsumerShell({super.key, required this.app});

  @override
  State<ConsumerShell> createState() => _ConsumerShellState();
}

class _ConsumerShellState extends State<ConsumerShell> {
  int _index = 0;
  int _refreshTick = 0;

  void _triggerRefresh() {
    setState(() => _refreshTick++);
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      ConsumerHomeTab(
        key: ValueKey('home_$_refreshTick'),
        app: widget.app,
        onNavigateToTab: (i) => setState(() => _index = i),
        onDataChanged: _triggerRefresh,
      ),
      ConsumerCatalogueTab(
        key: ValueKey('cat_$_refreshTick'),
        app: widget.app,
        onSubscribed: () {
          _triggerRefresh();
          setState(() => _index = 0);
        },
      ),
      ConsumerCalendarTab(
        key: ValueKey('cal_$_refreshTick'),
        app: widget.app,
      ),
      ConsumerWalletTab(
        key: ValueKey('wal_$_refreshTick'),
        app: widget.app,
        onRecharged: _triggerRefresh,
      ),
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
            Expanded(
              child: Text(
                widget.app.currentUser?.name ?? 'Daily Dairy',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _triggerRefresh,
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => showConfirmLogoutDialog(context, onConfirm: widget.app.logout),
          ),
        ],
      ),
      body: RoyalBackground(
        child: IndexedStack(index: _index, children: tabs),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFE2DAC9), width: 1.1)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.storefront_outlined),
              selectedIcon: Icon(Icons.storefront),
              label: 'Catalogue',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: 'Calendar',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet),
              label: 'Wallet',
            ),
          ],
        ),
      ),
    );
  }
}
