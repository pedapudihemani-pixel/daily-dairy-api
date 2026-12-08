import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../state/app_controller.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/info_banner.dart';
import '../../widgets/metric_tile.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';

class AdminDashboardTab extends StatefulWidget {
  final AppController app;

  const AdminDashboardTab({super.key, required this.app});

  @override
  State<AdminDashboardTab> createState() => _AdminDashboardTabState();
}

class _AdminDashboardTabState extends State<AdminDashboardTab> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _dash;
  List<dynamic> _complaints = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.app.api.get('/api/admin/dashboard'),
        widget.app.api.get('/api/admin/complaints'),
      ]);
      if (mounted) {
        setState(() {
          _dash = results[0];
          _complaints = (results[1]['complaints'] as List<dynamic>?) ?? [];
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resolveComplaint(Map<String, dynamic> cmp) async {
    final refundCtrl = TextEditingController(text: '60');
    final noteCtrl = TextEditingController(text: 'Refunded to prepaid wallet');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Resolve Complaint (${cmp['category']})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${cmp['customer_name']}: ${cmp['description']}'),
            const SizedBox(height: 12),
            TextField(
              controller: refundCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Refund to Wallet (₹)', prefixText: '₹ '),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Resolution Note'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Resolve & Refund'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final refundRupees = int.tryParse(refundCtrl.text.trim()) ?? 0;
    await widget.app.api.post('/api/admin/complaints/${cmp['id']}/resolve', {
      'refundPaise': refundRupees * 100,
      'resolutionNote': noteCtrl.text.trim(),
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return EmptyStateView(
        icon: Icons.error_outline,
        title: 'Dashboard error',
        message: _error!,
        actionLabel: 'Retry',
        onAction: _load,
      );
    }

    final totals = _dash!['totals'] as Map<String, dynamic>;
    final routes = (_dash!['routes'] as List<dynamic>?) ?? [];
    final lockout = _dash!['lockout'] as Map<String, dynamic>;
    final settings = _dash!['settings'] as Map<String, dynamic>;
    final openComplaints = _complaints.where((c) => c['status'] == 'open').toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (lockout['isLockedOut'] == true) ...[
            InfoBanner.warning(
              title: 'Morning Lockout Active (Past ${settings['lockoutTime']} IST)',
              message: 'Open stops have been auto-closed as "Missed delivery window" with ₹0 charge.',
            ),
            const SizedBox(height: 12),
          ],

          // Top Hero KPI: On-time Delivery Completion Rate
          Row(
            children: [
              Expanded(
                child: MetricTile(
                  label: 'On-Time Completion',
                  value: '${totals['completionRate']}%',
                  icon: Icons.verified_outlined,
                  subtitle: '${totals['delivered']}/${totals['total']} delivered',
                  accentColor: AppColors.success,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MetricTile(
                  label: "Today's Revenue",
                  value: AppFormatters.rupees((totals['revenuePaise'] as num?)?.toInt() ?? 0),
                  icon: Icons.currency_rupee,
                  subtitle: 'Not-deliv: ${totals['notDeliveredRate']}%',
                  accentColor: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: MetricTile(
                  label: 'Pending Stops',
                  value: '${totals['pending']}',
                  icon: Icons.schedule,
                  accentColor: AppColors.info,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MetricTile(
                  label: 'Open Complaints',
                  value: '${totals['openComplaints']}',
                  icon: Icons.report_problem_outlined,
                  accentColor: AppColors.danger,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),
          SectionHeader(
            title: "Today's Live Route Status (${_dash!['today']})",
            subtitle: 'Updates live as riders mark stops',
          ),
          const SizedBox(height: 10),

          for (final r in routes)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.delivery_dining, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${r['riderName']} (${r['riderPhone']})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                              Text('${r['hub']}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                        Text(
                          AppFormatters.rupees((r['revenuePaise'] as num?)?.toInt() ?? 0),
                          style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (r['total'] as num) > 0
                            ? ((r['delivered'] as num) / (r['total'] as num)).clamp(0.0, 1.0)
                            : 0.0,
                        minHeight: 7,
                        backgroundColor: AppColors.surfaceBg,
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.success),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        StatusBadge(label: 'Delivered: ${r['delivered']}', tone: BadgeTone.success),
                        StatusBadge(label: 'Pending: ${r['pending']}', tone: BadgeTone.info),
                        StatusBadge(label: 'Not Delivered: ${r['notDelivered']}', tone: BadgeTone.danger),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 20),
          SectionHeader(
            title: 'Complaint Queue (${openComplaints.length} Open)',
            subtitle: 'Resolve customer issues and refund directly to wallet',
          ),
          const SizedBox(height: 10),

          if (_complaints.isEmpty)
            const AppCard(child: Text('No complaints logged.'))
          else
            for (final c in _complaints)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text('${c['customer_name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                const SizedBox(width: 8),
                                StatusBadge(
                                  label: (c['category'] as String).toUpperCase(),
                                  tone: c['status'] == 'open' ? BadgeTone.danger : BadgeTone.success,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('${c['description']}', style: const TextStyle(fontSize: 13)),
                            if (c['status'] == 'resolved')
                              Text(
                                'Resolved • Refunded ${AppFormatters.rupees((c['refund_paise'] as num?)?.toInt() ?? 0)}',
                                style: const TextStyle(fontSize: 12, color: AppColors.success, fontWeight: FontWeight.w600),
                              ),
                          ],
                        ),
                      ),
                      if (c['status'] == 'open')
                        OutlinedButton(
                          onPressed: () => _resolveComplaint(c as Map<String, dynamic>),
                          child: const Text('Resolve'),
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
