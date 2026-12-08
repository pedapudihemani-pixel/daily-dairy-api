import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../../widgets/app_card.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';

class AdminOffersSettingsTab extends StatefulWidget {
  final AppController app;

  const AdminOffersSettingsTab({super.key, required this.app});

  @override
  State<AdminOffersSettingsTab> createState() => _AdminOffersSettingsTabState();
}

class _AdminOffersSettingsTabState extends State<AdminOffersSettingsTab> {
  bool _loading = true;
  bool _savingSettings = false;
  List<OfferModel> _offers = [];
  final _cutoffCtrl = TextEditingController(text: '20:00');
  final _lockoutCtrl = TextEditingController(text: '07:00');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cutoffCtrl.dispose();
    _lockoutCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        widget.app.api.get('/api/admin/offers'),
        widget.app.api.get('/api/admin/settings'),
      ]);
      final settings = res[1]['settings'] as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _offers = ((res[0]['offers'] as List<dynamic>?) ?? [])
              .map((e) => OfferModel.fromJson(e as Map<String, dynamic>))
              .toList();
          _cutoffCtrl.text = (settings['cutoffTime'] as String?) ?? '20:00';
          _lockoutCtrl.text = (settings['lockoutTime'] as String?) ?? '07:00';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _savingSettings = true);
    try {
      await widget.app.api.put('/api/admin/settings', {
        'cutoffTime': _cutoffCtrl.text.trim(),
        'lockoutTime': _lockoutCtrl.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('IST Cutoff & Lockout settings updated!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _savingSettings = false);
    }
  }

  Future<void> _createOfferDialog() async {
    final codeCtrl = TextEditingController(text: 'FESTIVE150');
    final titleCtrl = TextEditingController(text: '₹150 Festive Recharge Bonus');
    final valueCtrl = TextEditingController(text: '150');
    final minCtrl = TextEditingController(text: '2500');
    final limitCtrl = TextEditingController(text: '1');
    String type = 'recharge_bonus';
    String eligibility = 'all';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Create Offer'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Offer Code')),
                const SizedBox(height: 8),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Offer Type'),
                  items: const [
                    DropdownMenuItem(value: 'recharge_bonus', child: Text('Recharge Bonus')),
                    DropdownMenuItem(value: 'prepaid_free_days', child: Text('Prepaid Free Days')),
                    DropdownMenuItem(value: 'first_n_days_at_price', child: Text('First N Days @ ₹1')),
                  ],
                  onChanged: (v) => setDialogState(() => type = v!),
                ),
                const SizedBox(height: 8),
                TextField(controller: valueCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bonus / Value (₹)')),
                const SizedBox(height: 8),
                TextField(controller: minCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min Recharge (₹)')),
                const SizedBox(height: 8),
                TextField(controller: limitCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Usage Limit / Customer')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: eligibility,
                  decoration: const InputDecoration(labelText: 'Eligibility'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('All Customers')),
                    DropdownMenuItem(value: 'new_subscriber', child: Text('New Subscribers Only')),
                  ],
                  onChanged: (v) => setDialogState(() => eligibility = v!),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
          ],
        ),
      ),
    );
    if (ok != true) return;

    await widget.app.api.post('/api/admin/offers', {
      'code': codeCtrl.text.trim(),
      'title': titleCtrl.text.trim(),
      'description': titleCtrl.text.trim(),
      'type': type,
      'valuePaise': (int.tryParse(valueCtrl.text.trim()) ?? 100) * 100,
      'minRechargePaise': (int.tryParse(minCtrl.text.trim()) ?? 0) * 100,
      'eligibility': eligibility,
      'startDate': '2026-01-01',
      'endDate': '2027-12-31',
      'usageLimitPerUser': int.tryParse(limitCtrl.text.trim()) ?? 1,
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
          // Configurable IST Cutoff & Lockout Settings
          const SectionHeader(
            title: 'Operations Clock Settings (IST)',
            subtitle: 'Configure nightly order cutoff & morning rider lockout',
          ),
          const SizedBox(height: 10),
          AppCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _cutoffCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Order Cutoff (HH:MM IST)',
                          hintText: '20:00',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _lockoutCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Rider Lockout (HH:MM IST)',
                          hintText: '07:00',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: 'Save IST Settings',
                  icon: Icons.save_outlined,
                  loading: _savingSettings,
                  onPressed: _saveSettings,
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),
          SectionHeader(
            title: 'Offers & Campaigns (${_offers.length})',
            subtitle: 'Track redemptions and total discount given',
            trailing: ElevatedButton.icon(
              onPressed: _createOfferDialog,
              icon: const Icon(Icons.add, size: 17),
              label: const Text('New'),
            ),
          ),
          const SizedBox(height: 10),

          for (final o in _offers)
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
                              Text('${o.code} — ${o.title}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                              Text(
                                '${o.eligibility} • Limit: ${o.usageLimitPerUser}/user • ${o.startDate} → ${o.endDate}',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: o.isActive,
                          onChanged: (v) async {
                            await widget.app.api.patch('/api/admin/offers/${o.id}', {'isActive': v});
                            await _load();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        StatusBadge(label: 'Customers Used: ${o.uniqueCustomersUsed}', tone: BadgeTone.info),
                        StatusBadge(label: 'Discount Given: ${AppFormatters.rupees(o.totalDiscountPaise)}', tone: BadgeTone.success),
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
