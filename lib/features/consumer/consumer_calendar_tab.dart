import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../state/app_controller.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';

class ConsumerCalendarTab extends StatefulWidget {
  final AppController app;

  const ConsumerCalendarTab({super.key, required this.app});

  @override
  State<ConsumerCalendarTab> createState() => _ConsumerCalendarTabState();
}

class _ConsumerCalendarTabState extends State<ConsumerCalendarTab> {
  bool _loading = true;
  String? _error;
  List<dynamic> _deliveries = [];
  Set<String> _skippedDates = {};
  String _month = '';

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
      final res = await widget.app.api.get('/api/consumer/calendar');
      if (mounted) {
        setState(() {
          _month = (res['month'] as String?) ?? '';
          _deliveries = (res['deliveries'] as List<dynamic>?) ?? [];
          _skippedDates = ((res['skippedDates'] as List<dynamic>?) ?? []).map((e) => e.toString()).toSet();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _raiseComplaint(String? deliveryId) async {
    String category = 'spoilt';
    final descCtrl = TextEditingController();
    bool includePhoto = false;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Raise a Delivery Complaint', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'spoilt', label: Text('Spoilt')),
                  ButtonSegment(value: 'leaked', label: Text('Leaked')),
                  ButtonSegment(value: 'missed', label: Text('Missed')),
                ],
                selected: {category},
                onSelectionChanged: (s) => setModalState(() => category = s.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Describe the issue',
                  hintText: 'e.g. Milk pouch had a small leak...',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Attach photo proof (demo)'),
                value: includePhoto,
                onChanged: (v) => setModalState(() => includePhoto = v),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () async {
                  if (descCtrl.text.trim().isEmpty) return;
                  await widget.app.api.post('/api/consumer/complaints', {
                    'deliveryId': deliveryId,
                    'category': category,
                    'description': descCtrl.text.trim(),
                    if (includePhoto) 'photoBase64': 'demo_complaint_photo_attached',
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
                child: const Text('Submit Complaint'),
              ),
            ],
          ),
        ),
      ),
    );

    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Complaint raised! Ops team will review & refund to wallet.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return EmptyStateView(
        icon: Icons.calendar_today,
        title: 'Could not load calendar',
        message: _error!,
        actionLabel: 'Retry',
        onAction: _load,
      );
    }

    final statusByDate = <String, String>{};
    for (final d in _deliveries) {
      statusByDate[d['delivery_date'] as String] = d['status'] as String;
    }
    for (final s in _skippedDates) {
      statusByDate.putIfAbsent(s, () => 'skipped');
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionHeader(
            title: 'Delivery Calendar ($_month)',
            subtitle: 'Green = Delivered • Amber = Skipped • Red = Not Delivered',
            trailing: TextButton.icon(
              onPressed: () => _raiseComplaint(null),
              icon: const Icon(Icons.report_problem_outlined, size: 17),
              label: const Text('Issue'),
            ),
          ),
          const SizedBox(height: 12),

          // Compact visual month strip
          AppCard(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(31, (idx) {
                final day = idx + 1;
                final dateStr = '$_month-${day.toString().padLeft(2, '0')}';
                final st = statusByDate[dateStr];
                final (bg, fg) = switch (st) {
                  'delivered' => (AppColors.successBg, AppColors.success),
                  'skipped' => (AppColors.warningBg, AppColors.warning),
                  'not_delivered' => (AppColors.dangerBg, AppColors.danger),
                  'pending' => (AppColors.infoBg, AppColors.info),
                  _ => (AppColors.surfaceBg, AppColors.textSecondary),
                };

                return Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(10),
                    border: st != null ? Border.all(color: fg.withValues(alpha: 0.4)) : null,
                  ),
                  child: Text(
                    '$day',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: fg),
                  ),
                );
              }),
            ),
          ),

          const SizedBox(height: 18),
          const SectionHeader(title: 'Delivery History'),
          const SizedBox(height: 10),

          if (_deliveries.isEmpty)
            const AppCard(
              child: EmptyStateView(
                icon: Icons.history,
                title: 'No deliveries this month yet',
                message: 'Once your morning deliveries begin, every day will appear here.',
              ),
            )
          else
            for (final d in _deliveries)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppFormatters.shortDate(d['delivery_date'] as String),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              ((d['items'] as List<dynamic>?) ?? [])
                                  .map((i) => '${i['quantity']}x ${i['name']}')
                                  .join(', '),
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                            if (d['not_delivered_reason'] != null)
                              Text(
                                'Reason: ${d['not_delivered_reason']}',
                                style: const TextStyle(fontSize: 12, color: AppColors.danger, fontWeight: FontWeight.w600),
                              ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          StatusBadge.fromDeliveryStatus(d['status'] as String),
                          const SizedBox(height: 4),
                          Text(
                            AppFormatters.rupees((d['charged_paise'] as num?)?.toInt() ?? 0),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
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
