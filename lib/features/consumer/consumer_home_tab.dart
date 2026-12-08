import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/info_banner.dart';
import '../../widgets/metric_tile.dart';
import '../../widgets/product_avatar.dart';
import '../../widgets/quantity_stepper.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';

class ConsumerHomeTab extends StatefulWidget {
  final AppController app;
  final ValueChanged<int> onNavigateToTab;
  final VoidCallback onDataChanged;

  const ConsumerHomeTab({
    super.key,
    required this.app,
    required this.onNavigateToTab,
    required this.onDataChanged,
  });

  @override
  State<ConsumerHomeTab> createState() => _ConsumerHomeTabState();
}

class _ConsumerHomeTabState extends State<ConsumerHomeTab> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;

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
      final res = await widget.app.api.get('/api/consumer/home');
      if (mounted) setState(() => _data = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _skipTomorrow(SubscriptionModel sub) async {
    try {
      final res = await widget.app.api.post('/api/consumer/subscriptions/skip', {
        'subscriptionId': sub.id,
      });
      if (!mounted) return;
      final msg = (res['message'] as String?) ?? 'Skipped!';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), duration: const Duration(seconds: 4)),
      );
      await _load();
      widget.onDataChanged();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
      );
    }
  }

  Future<void> _showPauseDialog(SubscriptionModel sub, CutoffInfo cutoff) async {
    final baseDate = DateTime.tryParse(cutoff.earliestEditableDate) ?? DateTime.now().add(const Duration(days: 1));
    final range = await showDateRangePicker(
      context: context,
      firstDate: baseDate,
      lastDate: baseDate.add(const Duration(days: 60)),
      initialDateRange: DateTimeRange(start: baseDate, end: baseDate.add(const Duration(days: 3))),
      helpText: 'Pause for Vacation (Streak stays frozen)',
    );
    if (range == null) return;

    String fmt(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    try {
      final res = await widget.app.api.post('/api/consumer/subscriptions/${sub.id}/pause', {
        'pauseStart': fmt(range.start),
        'pauseEnd': fmt(range.end),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((res['message'] as String?) ?? 'Paused')),
      );
      await _load();
      widget.onDataChanged();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
      );
    }
  }

  Future<void> _showQuantitySheet(SubscriptionModel sub, CutoffInfo cutoff) async {
    int qty = sub.quantity;
    final confirmed = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Change Quantity — ${sub.productName}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(cutoff.message, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${sub.productUnit} (${AppFormatters.rupees(sub.pricePaise)} each)'),
                  QuantityStepper(value: qty, onChanged: (v) => setModalState(() => qty = v)),
                ],
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, qty),
                child: Text('Update to $qty'),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == null) return;

    try {
      final res = await widget.app.api.patch('/api/consumer/subscriptions/${sub.id}/quantity', {
        'quantity': confirmed,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((res['message'] as String?) ?? 'Updated')),
      );
      await _load();
      widget.onDataChanged();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
      );
    }
  }

  Future<void> _editDeliveryInstructions(String current) async {
    final ctrl = TextEditingController(text: current);
    const presets = [
      'Leave at the door',
      'Ring the bell once',
      'Hang the bag on the gate',
      'Hand over to security guard',
    ];

    final updated = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Delivery Instructions', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: presets
                  .map(
                    (p) => ActionChip(
                      label: Text(p),
                      onPressed: () => ctrl.text = p,
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Instructions for morning rider'),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Save Instructions'),
            ),
          ],
        ),
      ),
    );
    if (updated == null || updated.isEmpty) return;

    await widget.app.api.put('/api/consumer/delivery-instructions', {
      'deliveryInstructions': updated,
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return EmptyStateView(
        icon: Icons.cloud_off,
        title: 'Could not load dashboard',
        message: _error!,
        actionLabel: 'Retry',
        onAction: _load,
      );
    }

    final user = UserModel.fromJson(_data!['user'] as Map<String, dynamic>);
    final cutoff = CutoffInfo.fromJson(_data!['cutoff'] as Map<String, dynamic>);
    final wallet = _data!['wallet'] as Map<String, dynamic>;
    final streak = _data!['streak'] as Map<String, dynamic>;
    final subs = ((_data!['subscriptions'] as List<dynamic>?) ?? [])
        .map((e) => SubscriptionModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final addons = (_data!['upcomingAddons'] as List<dynamic>?) ?? [];
    final overrides = (_data!['upcomingOverrides'] as List<dynamic>?) ?? [];
    final offers = ((_data!['offers'] as List<dynamic>?) ?? [])
        .map((e) => OfferModel.fromJson(e as Map<String, dynamic>))
        .toList();

    final lowBalance = wallet['lowBalanceWarning'] == true;
    final balancePaise = (wallet['balancePaise'] as num?)?.toInt() ?? 0;
    final daysCovered = wallet['daysCovered'];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Royal Morning Cutoff Hero Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF15533E), AppColors.primary, AppColors.primaryDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.royalGold.withValues(alpha: 0.55),
                width: 1.2,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.royalGold.withValues(alpha: 0.45)),
                  ),
                  child: Icon(
                    cutoff.afterCutoff ? Icons.lock_clock_outlined : Icons.schedule_rounded,
                    color: AppColors.royalGold,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cutoff.afterCutoff
                            ? 'PAST ${cutoff.cutoffTime} IST CUTOFF'
                            : 'NIGHTLY CUTOFF • ${cutoff.cutoffTime} IST',
                        style: const TextStyle(
                          color: AppColors.royalGold,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cutoff.message,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Low Balance Warning (< 2 days)
          if (lowBalance) ...[
            InfoBanner.danger(
              title: 'Low Prepaid Balance',
              message: (wallet['warningMessage'] as String?) ?? 'Balance covers fewer than 2 days.',
              trailing: TextButton(
                onPressed: () => widget.onNavigateToTab(3),
                child: const Text('Recharge'),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Top KPI Row: Wallet + Streak + Empty Bottles
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => widget.onNavigateToTab(3),
                  child: MetricTile(
                    label: 'Wallet',
                    value: AppFormatters.rupees(balancePaise),
                    icon: Icons.account_balance_wallet,
                    subtitle: daysCovered != null ? '$daysCovered days left' : 'Tap to top up',
                    accentColor: lowBalance ? AppColors.danger : AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MetricTile(
                  label: 'Delivery Streak',
                  value: '${streak['streakDays'] ?? 0} Days',
                  icon: Icons.local_fire_department_rounded,
                  accentColor: AppColors.royalGold,
                  subtitle: streak['nextMilestone'] != null
                      ? '${streak['nextMilestone']['daysRemaining']}d to ${streak['nextMilestone']['badgeName']}'
                      : 'All badges unlocked',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Streak Milestones + Empty Bottles Strip
          _buildStreakMilestonesCard(streak),
          const SizedBox(height: 10),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.recycling, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Empty Glass Bottles Due: ${user.emptyBottlesDue}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      const Text(
                        'Leave rinsed bottles outside for your morning rider.',
                        style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Active Subscriptions
          SectionHeader(
            title: 'Your Subscriptions',
            subtitle: 'Skip tomorrow, pause for vacation, or adjust quantity',
            trailing: TextButton.icon(
              onPressed: () => widget.onNavigateToTab(1),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add'),
            ),
          ),
          const SizedBox(height: 10),

          if (subs.isEmpty)
            AppCard(
              child: EmptyStateView(
                icon: Icons.local_drink_outlined,
                title: 'No active subscription yet',
                message: 'Start a daily milk subscription! New subscribers get First 7 Days at ₹1.',
                actionLabel: 'Browse Catalogue',
                onAction: () => widget.onNavigateToTab(1),
              ),
            )
          else
            for (final sub in subs) ...[
              _buildSubscriptionCard(sub, cutoff, overrides),
              const SizedBox(height: 10),
            ],

          // Upcoming Add-ons
          if (addons.isNotEmpty) ...[
            const SizedBox(height: 12),
            const SectionHeader(title: 'Scheduled One-Time Add-ons'),
            const SizedBox(height: 8),
            for (final a in addons)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ProductAvatar(
                        category: 'Add-on',
                        productName: a['product_name'] as String?,
                        size: 42,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${a['quantity']}x ${a['product_name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(
                              'For ${AppFormatters.shortDate(a['delivery_date'] as String)}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const StatusBadge(label: 'Add-on', tone: BadgeTone.info),
                    ],
                  ),
                ),
              ),
          ],

          const SizedBox(height: 16),

          // Delivery Instructions
          SectionHeader(
            title: 'Delivery Instructions',
            trailing: TextButton(
              onPressed: () => _editDeliveryInstructions(user.deliveryInstructions),
              child: const Text('Edit'),
            ),
          ),
          const SizedBox(height: 8),
          AppCard(
            onTap: () => _editDeliveryInstructions(user.deliveryInstructions),
            child: Row(
              children: [
                const Icon(Icons.door_front_door_outlined, color: AppColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.deliveryInstructions.isNotEmpty ? user.deliveryInstructions : 'Tap to set instructions',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.address,
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Active Offers Strip
          if (offers.isNotEmpty) ...[
            const SizedBox(height: 20),
            const SectionHeader(title: 'Available Offers', subtitle: 'Server-verified savings applied automatically'),
            const SizedBox(height: 8),
            for (final o in offers)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  color: o.eligible ? AppColors.primaryLight : Colors.white,
                  borderColor: o.eligible ? AppColors.primary.withValues(alpha: 0.35) : AppColors.border,
                  child: Row(
                    children: [
                      const Icon(Icons.local_offer_outlined, color: AppColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${o.code} — ${o.title}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                            const SizedBox(height: 2),
                            Text(o.description, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                            if (!o.eligible && o.ineligibleReason != null)
                              Text(o.ineligibleReason!, style: const TextStyle(fontSize: 11.5, color: AppColors.warning, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildStreakMilestonesCard(Map<String, dynamic> streak) {
    final days = (streak['streakDays'] as num?)?.toInt() ?? 0;
    final next = streak['nextMilestone'] as Map<String, dynamic>?;
    final earned = (streak['earnedMilestones'] as List<dynamic>?) ?? [];
    final earnedDays = earned.map((e) => (e['milestone_days'] as num?)?.toInt()).toSet();
    final targetDays = (next?['days'] as num?)?.toInt() ?? 90;
    final progress = (days / targetDays).clamp(0.0, 1.0);

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.royalGoldLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.workspace_premium_rounded, color: AppColors.royalGold, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  next != null
                      ? '$days / $targetDays days to ${next['badgeName']}'
                      : 'All Streak Milestones Unlocked',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
              ),
              if (next != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.royalGoldLight,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.royalGold.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    '+${AppFormatters.rupees((next['rewardValuePaise'] as num?)?.toInt() ?? 0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: Color(0xFF8C6214),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.royalGoldLight,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.royalGold),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final m in [(7, '7d Early Bird', '₹25'), (30, '30d Regular', '₹60'), (90, '90d Gold', '₹200')])
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: earnedDays.contains(m.$1) ? AppColors.successBg : AppColors.surfaceBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: earnedDays.contains(m.$1) ? AppColors.success : AppColors.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        earnedDays.contains(m.$1) ? Icons.verified_rounded : Icons.lock_outline_rounded,
                        size: 13,
                        color: earnedDays.contains(m.$1) ? AppColors.success : AppColors.royalGold,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${m.$2} (${m.$3})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: earnedDays.contains(m.$1) ? AppColors.success : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Vacation pauses freeze your streak safely without resetting it.',
            style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionCard(SubscriptionModel sub, CutoffInfo cutoff, List<dynamic> overrides) {
    final skippedTomorrow = overrides.any(
      (o) => o['subscription_id'] == sub.id && o['delivery_date'] == cutoff.tomorrow && o['action'] == 'skip',
    );
    final hasPause = sub.pauseStart != null && sub.pauseEnd != null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProductAvatar(
                category: 'Milk',
                productName: sub.productName,
                size: 46,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${sub.quantity} × ${sub.productName}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    Text(
                      '${sub.productUnit} • ${AppFormatters.rupees(sub.pricePaise * sub.quantity)}/delivery • ${AppFormatters.frequencyLabel(sub.frequency, sub.weekdays)}',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (skippedTomorrow)
                const StatusBadge(label: 'Skipped Tmrw', tone: BadgeTone.warning)
              else
                const StatusBadge(label: 'Active', tone: BadgeTone.success),
            ],
          ),
          if (hasPause) ...[
            const SizedBox(height: 8),
            Text(
              'Paused: ${AppFormatters.shortDate(sub.pauseStart!)} → ${AppFormatters.shortDate(sub.pauseEnd!)} (Streak frozen)',
              style: const TextStyle(fontSize: 12, color: AppColors.warning, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _skipTomorrow(sub),
                icon: const Icon(Icons.event_busy, size: 16),
                label: Text(cutoff.afterCutoff ? 'Skip Day After' : 'Skip Tomorrow'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showPauseDialog(sub, cutoff),
                icon: const Icon(Icons.beach_access_outlined, size: 16),
                label: const Text('Pause Vacation'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showQuantitySheet(sub, cutoff),
                icon: const Icon(Icons.tune, size: 16),
                label: const Text('Qty'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
