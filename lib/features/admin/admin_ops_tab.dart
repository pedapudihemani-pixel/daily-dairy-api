import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../state/app_controller.dart';
import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';

class AdminOpsTab extends StatefulWidget {
  final AppController app;

  const AdminOpsTab({super.key, required this.app});

  @override
  State<AdminOpsTab> createState() => _AdminOpsTabState();
}

class _AdminOpsTabState extends State<AdminOpsTab> {
  bool _loading = true;
  List<dynamic> _customers = [];
  List<dynamic> _riders = [];
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        widget.app.api.get('/api/admin/customers'),
        widget.app.api.get('/api/admin/riders'),
      ]);
      if (mounted) {
        setState(() {
          _customers = (res[0]['customers'] as List<dynamic>?) ?? [];
          _riders = (res[1]['riders'] as List<dynamic>?) ?? [];
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _adjustWallet(Map<String, dynamic> cust) async {
    final amountCtrl = TextEditingController(text: '100');
    final reasonCtrl = TextEditingController();
    bool isCredit = true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Wallet Adjust — ${cust['name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Credit (+)')),
                  ButtonSegment(value: false, label: Text('Debit (-)')),
                ],
                selected: {isCredit},
                onSelectionChanged: (s) => setDialogState(() => isCredit = s.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount (₹)', prefixText: '₹ '),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Reason (Required)',
                  hintText: 'e.g. Goodwill credit for delayed delivery',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                if (reasonCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;

    final amt = (int.tryParse(amountCtrl.text.trim()) ?? 0) * 100;
    await widget.app.api.post('/api/admin/customers/${cust['id']}/wallet-adjust', {
      'amountPaise': isCredit ? amt : -amt,
      'reason': reasonCtrl.text.trim(),
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Wallet updated!')));
    await _load();
  }

  Future<void> _assignRider(Map<String, dynamic> cust) async {
    String? chosen = cust['riderId'] as String?;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Assign Rider — ${cust['name']}'),
          content: RadioGroup<String>(
            groupValue: chosen,
            onChanged: (v) => setDialogState(() => chosen = v),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: _riders
                  .map((r) => RadioListTile<String>(
                        value: r['id'] as String,
                        title: Text('${r['name']}'),
                        subtitle: Text('${r['address']}'),
                      ))
                  .toList(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Assign')),
          ],
        ),
      ),
    );
    if (ok != true || chosen == null) return;

    await widget.app.api.put('/api/admin/customers/${cust['id']}/assign-rider', {'riderId': chosen});
    await _load();
  }

  Future<void> _addRider() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final hubCtrl = TextEditingController(text: 'Whitefield Hub, Bengaluru');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add New Rider'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Rider Name')),
            const SizedBox(height: 10),
            TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: '10-digit Phone')),
            const SizedBox(height: 10),
            TextField(controller: hubCtrl, decoration: const InputDecoration(labelText: 'Hub / Zone')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add Rider')),
        ],
      ),
    );
    if (ok != true) return;

    await widget.app.api.post('/api/admin/riders', {
      'name': nameCtrl.text.trim(),
      'phone': phoneCtrl.text.trim(),
      'hub': hubCtrl.text.trim(),
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionHeader(
            title: 'Riders (${_riders.length})',
            subtitle: 'Manage delivery fleet & route assignments',
            trailing: ElevatedButton.icon(
              onPressed: _addRider,
              icon: const Icon(Icons.person_add, size: 17),
              label: const Text('Add'),
            ),
          ),
          const SizedBox(height: 10),
          for (final r in _riders)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.all(13),
                child: Row(
                  children: [
                    const Icon(Icons.delivery_dining, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${r['name']} • ${r['phone']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${r['address']}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                    Text('${r['assigned_customers']} stops', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 20),
          SectionHeader(
            title: 'Customers (${_customers.length})',
            subtitle: 'Subscriptions, wallet balance, manual credits & rider routing',
          ),
          const SizedBox(height: 10),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search customers by name, phone, or rider...',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 10),

          for (final c in _customers.where((c) {
            if (_searchQuery.isEmpty) return true;
            final hay = '${c['name']} ${c['phone']} ${c['riderName'] ?? ''}'.toLowerCase();
            return hay.contains(_searchQuery);
          }))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${c['name']} (${c['phone']})', style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(
                                'Rider: ${c['riderName'] ?? 'Unassigned'} • Streak: ${c['streakDays']}d',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          AppFormatters.rupees((c['walletBalancePaise'] as num).toInt()),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      ((c['subscriptions'] as List<dynamic>?) ?? []).isEmpty
                          ? 'No active subscription'
                          : (c['subscriptions'] as List<dynamic>)
                              .map((s) => '${s['quantity']}x ${s['product_name']} (${s['frequency']})')
                              .join(' • '),
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _adjustWallet(c as Map<String, dynamic>),
                          icon: const Icon(Icons.account_balance_wallet_outlined, size: 15),
                          label: const Text('Credit / Debit'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _assignRider(c as Map<String, dynamic>),
                          icon: const Icon(Icons.route_outlined, size: 15),
                          label: const Text('Assign Rider'),
                        ),
                      ],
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
