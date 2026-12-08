import 'dart:math';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/offline_queue.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/info_banner.dart';
import '../../widgets/metric_tile.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';

class RiderShell extends StatefulWidget {
  final AppController app;

  const RiderShell({super.key, required this.app});

  @override
  State<RiderShell> createState() => _RiderShellState();
}

class _RiderShellState extends State<RiderShell> {
  final OfflineQueueStorage _queue = OfflineQueueStorage();
  bool _loading = true;
  bool _syncing = false;
  bool _simulateOffline = false;
  bool _showTomorrow = false;
  String _stopFilter = 'all'; // all | pending | done
  String? _error;

  String _routeDate = '';
  bool _isLockedOut = false;
  String _lockoutTime = '07:00';
  List<dynamic> _loadSummary = [];
  List<DeliveryStopModel> _stops = [];
  List<OfflineDeliveryAction> _pendingQueue = [];

  @override
  void initState() {
    super.initState();
    _loadRoute();
  }

  String _tomorrowDateStr() {
    // IST tomorrow approximation for query toggle
    final istNow = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final tmrw = istNow.add(const Duration(days: 1));
    return '${tmrw.year}-${tmrw.month.toString().padLeft(2, '0')}-${tmrw.day.toString().padLeft(2, '0')}';
  }

  Future<void> _loadRoute() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    _pendingQueue = await _queue.getPendingActions();

    if (!_simulateOffline) {
      try {
        final query = _showTomorrow ? {'date': _tomorrowDateStr()} : null;
        final res = await widget.app.api.get('/api/rider/route', query: query);
        if (!_showTomorrow) {
          await _queue.cacheRouteJson(res);
        }
        _applyRouteJson(res);
        setState(() => _loading = false);
        return;
      } catch (e) {
        // Fallback to cached route if network is down
        final cached = await _queue.getCachedRouteJson();
        if (cached != null && !_showTomorrow) {
          _applyRouteJson(cached);
          setState(() {
            _loading = false;
            _error = 'Offline mode: showing cached route. Actions will queue safely.';
          });
          return;
        }
        setState(() {
          _loading = false;
          _error = e.toString();
        });
        return;
      }
    } else {
      final cached = await _queue.getCachedRouteJson();
      if (cached != null) {
        _applyRouteJson(cached);
      }
      setState(() => _loading = false);
    }
  }

  void _applyRouteJson(Map<String, dynamic> res) {
    final lockout = (res['lockout'] as Map<String, dynamic>?) ?? {};
    final queuedByDelivery = {for (final a in _pendingQueue) a.deliveryId: a};

    final parsedStops = ((res['stops'] as List<dynamic>?) ?? []).map((raw) {
      final stop = DeliveryStopModel.fromJson(raw as Map<String, dynamic>);
      final queued = queuedByDelivery[stop.id];
      if (queued != null) {
        return stop.copyWith(
          status: queued.status,
          notDeliveredReason: queued.notDeliveredReason,
          isQueuedOffline: true,
        );
      }
      return stop;
    }).toList();

    _routeDate = (res['date'] as String?) ?? '';
    _isLockedOut = lockout['isLockedOut'] == true;
    _lockoutTime = (lockout['lockoutTime'] as String?) ?? '07:00';
    _loadSummary = (res['loadSummary'] as List<dynamic>?) ?? [];
    _stops = parsedStops;
  }

  Future<void> _openMaps(DeliveryStopModel stop) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${stop.lat},${stop.lng}',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Maps app.')),
      );
    }
  }

  String _makeIdempotencyKey(String deliveryId) {
    final rand = Random().nextInt(999999);
    return 'rider_${deliveryId}_${DateTime.now().millisecondsSinceEpoch}_$rand';
  }

  Future<void> _confirmDelivered(DeliveryStopModel stop) async {
    int bottlesCollected = 0;
    String proofType = 'gps';

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Confirm Delivery — ${stop.customerName}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(stop.items.map((i) => '${i.quantity}x ${i.name}').join(', '), style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 14),
              const Text('Proof of Delivery', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'gps', icon: Icon(Icons.my_location, size: 16), label: Text('GPS + Time')),
                  ButtonSegment(value: 'photo', icon: Icon(Icons.camera_alt, size: 16), label: Text('Door Photo')),
                ],
                selected: {proofType},
                onSelectionChanged: (s) => setModalState(() => proofType = s.first),
              ),
              if (stop.emptyBottlesDue > 0) ...[
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Empty Bottles Collected (Due: ${stop.emptyBottlesDue})'),
                    Row(
                      children: [
                        IconButton(
                          onPressed: bottlesCollected > 0 ? () => setModalState(() => bottlesCollected--) : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text('$bottlesCollected', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        IconButton(
                          onPressed: bottlesCollected < stop.emptyBottlesDue
                              ? () => setModalState(() => bottlesCollected++)
                              : null,
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.check_circle),
                label: const Text('Mark Delivered'),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed != true) return;

    final action = OfflineDeliveryAction(
      idempotencyKey: _makeIdempotencyKey(stop.id),
      deliveryId: stop.id,
      status: 'delivered',
      proofType: proofType,
      proofLat: stop.lat,
      proofLng: stop.lng,
      proofPhotoBase64: proofType == 'photo' ? 'demo_doorstep_photo_captured' : null,
      bottlesCollected: bottlesCollected,
      clientTimestampMs: DateTime.now().millisecondsSinceEpoch,
      clientClockOffsetMs: widget.app.api.serverClockOffsetMs,
    );

    await _submitAction(stop, action);
  }

  Future<void> _confirmNotDelivered(DeliveryStopModel stop) async {
    const reasons = [
      'Customer unavailable',
      'Gate locked',
      'Address not found',
    ];

    final reason = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Not Delivered — ${stop.customerName}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('Customer wallet will NOT be charged. Select a reason:', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 14),
            for (final r in reasons)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.riderBorder),
                  ),
                  onPressed: () => Navigator.pop(ctx, r),
                  child: Text(r),
                ),
              ),
          ],
        ),
      ),
    );

    if (reason == null) return;

    final action = OfflineDeliveryAction(
      idempotencyKey: _makeIdempotencyKey(stop.id),
      deliveryId: stop.id,
      status: 'not_delivered',
      notDeliveredReason: reason,
      clientTimestampMs: DateTime.now().millisecondsSinceEpoch,
      clientClockOffsetMs: widget.app.api.serverClockOffsetMs,
    );

    await _submitAction(stop, action);
  }

  Future<void> _submitAction(DeliveryStopModel stop, OfflineDeliveryAction action) async {
    if (_simulateOffline) {
      await _enqueueOffline(stop, action);
      return;
    }

    try {
      await widget.app.api.post('/api/rider/deliveries/${stop.id}/mark', action.toJson());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(action.status == 'delivered'
              ? 'Delivered: ${stop.customerName}'
              : 'Not delivered: ${stop.customerName} (${action.notDeliveredReason})'),
        ),
      );
      await _loadRoute();
    } on ApiException catch (e) {
      // Server-side business rejection (e.g. 7:00 AM IST lockout) — do NOT queue
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
      );
      await _loadRoute();
    } catch (_) {
      // Network failure — queue offline seamlessly!
      await _enqueueOffline(stop, action);
    }
  }

  Future<void> _enqueueOffline(DeliveryStopModel stop, OfflineDeliveryAction action) async {
    await _queue.enqueue(action);
    _pendingQueue = await _queue.getPendingActions();
    setState(() {
      _stops = _stops
          .map((s) => s.id == stop.id
              ? s.copyWith(
                  status: action.status,
                  notDeliveredReason: action.notDeliveredReason,
                  isQueuedOffline: true,
                )
              : s)
          .toList();
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Queued offline (${_pendingQueue.length} pending sync)')),
    );
  }

  Future<void> _syncOfflineQueue() async {
    if (_pendingQueue.isEmpty) return;
    setState(() => _syncing = true);
    try {
      final res = await widget.app.api.post('/api/rider/sync', {
        'actions': _pendingQueue.map((a) => a.toJson()).toList(),
      });
      final results = (res['results'] as List<dynamic>?) ?? [];
      final completedKeys = <String>{};
      int okCount = 0;
      int rejectedCount = 0;

      for (final r in results) {
        final key = r['idempotencyKey'] as String?;
        if (r['ok'] == true || r['code'] == 'LOCKOUT_ACTIVE') {
          if (key != null) completedKeys.add(key);
        }
        if (r['ok'] == true) {
          okCount++;
        } else {
          rejectedCount++;
        }
      }

      await _queue.removeByKeys(completedKeys);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sync complete: $okCount synced${rejectedCount > 0 ? ', $rejectedCount rejected by server' : ''}.'),
        ),
      );
      await _loadRoute();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sync failed: $e'), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deliveredCount = _stops.where((s) => s.status == 'delivered').length;
    final pendingCount = _stops.where((s) => s.status == 'pending').length;
    final notDelCount = _stops.where((s) => s.status == 'not_delivered').length;
    final progress = _stops.isEmpty ? 0.0 : (deliveredCount + notDelCount) / _stops.length;
    final visibleStops = switch (_stopFilter) {
      'pending' => _stops.where((s) => s.status == 'pending').toList(),
      'done' => _stops.where((s) => s.status != 'pending').toList(),
      _ => _stops,
    };

    return Theme(
      data: AppTheme.riderDarkTheme(),
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.app.currentUser?.name ?? 'Rider Route', style: const TextStyle(fontSize: 17)),
              Text(
                _routeDate.isNotEmpty ? 'Route: ${AppFormatters.shortDate(_routeDate)}' : 'Morning Route',
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() => _showTomorrow = !_showTomorrow);
                _loadRoute();
              },
              child: Text(_showTomorrow ? 'Today' : 'Tomorrow'),
            ),
            IconButton(
              tooltip: _simulateOffline ? 'Go Online' : 'Simulate Offline',
              icon: Icon(
                _simulateOffline ? Icons.wifi_off : Icons.wifi,
                color: _simulateOffline ? AppColors.warning : AppColors.riderAccent,
              ),
              onPressed: () {
                setState(() => _simulateOffline = !_simulateOffline);
                if (!_simulateOffline && _pendingQueue.isNotEmpty) {
                  _syncOfflineQueue();
                } else {
                  _loadRoute();
                }
              },
            ),
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
              onPressed: widget.app.logout,
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadRoute,
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    // Offline Queue Banner
                    if (_simulateOffline || _pendingQueue.isNotEmpty) ...[
                      InfoBanner.warning(
                        title: _simulateOffline ? 'Offline Mode Active' : '${_pendingQueue.length} Action(s) Queued Offline',
                        message: _simulateOffline
                            ? 'Mark stops normally — actions queue locally with unique idempotency keys.'
                            : 'Tap Sync Now to upload queued deliveries without duplicates.',
                        trailing: _pendingQueue.isNotEmpty && !_simulateOffline
                            ? ElevatedButton(
                                style: ElevatedButton.styleFrom(minimumSize: const Size(84, 38)),
                                onPressed: _syncing ? null : _syncOfflineQueue,
                                child: Text(_syncing ? '...' : 'Sync'),
                              )
                            : null,
                      ),
                      const SizedBox(height: 10),
                    ],

                    // 7:00 AM IST Lockout Banner
                    if (_isLockedOut && !_showTomorrow) ...[
                      InfoBanner.danger(
                        title: 'Delivery Lockout Active (Past $_lockoutTime IST)',
                        message: 'Server-enforced lockout: remaining open stops are marked "Missed delivery window" with ₹0 charge.',
                      ),
                      const SizedBox(height: 10),
                    ],

                    if (_error != null) ...[
                      InfoBanner.info(title: 'Sync Notice', message: _error!),
                      const SizedBox(height: 10),
                    ],

                    // KPI Row + Shift Progress Bar
                    Row(
                      children: [
                        Expanded(child: MetricTile(label: 'Done', value: '$deliveredCount', icon: Icons.check_circle, accentColor: AppColors.riderAccent)),
                        const SizedBox(width: 8),
                        Expanded(child: MetricTile(label: 'Left', value: '$pendingCount', icon: Icons.schedule, accentColor: AppColors.info)),
                        const SizedBox(width: 8),
                        Expanded(child: MetricTile(label: 'Missed', value: '$notDelCount', icon: Icons.cancel, accentColor: AppColors.danger)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Shift Progress', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                              Text(
                                '${(progress * 100).round()}% completed',
                                style: const TextStyle(color: AppColors.riderAccent, fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 8,
                              backgroundColor: AppColors.riderBg,
                              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.riderAccent),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Hub Load Summary at Shift Start
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionHeader(
                            title: 'Hub Load Summary',
                            subtitle: 'Total units to pick up before leaving hub',
                          ),
                          const SizedBox(height: 10),
                          if (_loadSummary.isEmpty)
                            const Text('No items scheduled for this date.', style: TextStyle(color: Colors.white60))
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _loadSummary
                                  .map((item) => Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: AppColors.riderBg,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: AppColors.riderBorder),
                                        ),
                                        child: Text(
                                          '${item['quantity']} × ${item['name']} (${item['unit']})',
                                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                        ),
                                      ))
                                  .toList(),
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),
                    SectionHeader(
                      title: 'Ordered Stops (${visibleStops.length}/${_stops.length})',
                      subtitle: _showTomorrow
                          ? 'Preview of tomorrow\'s route (updates live with skips)'
                          : 'Tap Delivered or Not Delivered one-handed',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text('All (${_stops.length})'),
                          selected: _stopFilter == 'all',
                          onSelected: (_) => setState(() => _stopFilter = 'all'),
                        ),
                        ChoiceChip(
                          label: Text('Pending ($pendingCount)'),
                          selected: _stopFilter == 'pending',
                          onSelected: (_) => setState(() => _stopFilter = 'pending'),
                        ),
                        ChoiceChip(
                          label: Text('Completed (${deliveredCount + notDelCount})'),
                          selected: _stopFilter == 'done',
                          onSelected: (_) => setState(() => _stopFilter = 'done'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (visibleStops.isEmpty)
                      const AppCard(
                        child: EmptyStateView(
                          icon: Icons.route,
                          title: 'No stops match this filter',
                          message: 'Switch filter or pull to refresh.',
                        ),
                      )
                    else
                      for (final stop in visibleStops) ...[
                        _buildStopCard(stop),
                        const SizedBox(height: 12),
                      ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildStopCard(DeliveryStopModel stop) {
    final isDone = stop.status == 'delivered' || stop.status == 'not_delivered';
    final canAct = !isDone && !_showTomorrow && (!_isLockedOut || _simulateOffline);

    return AppCard(
      borderColor: stop.status == 'delivered'
          ? AppColors.riderAccent.withValues(alpha: 0.5)
          : stop.status == 'not_delivered'
              ? AppColors.danger.withValues(alpha: 0.5)
              : AppColors.riderBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: AppColors.riderAccent.withValues(alpha: 0.18),
                child: Text(
                  '${stop.stopOrder}',
                  style: const TextStyle(color: AppColors.riderAccent, fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  stop.customerName,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              if (stop.isQueuedOffline)
                const StatusBadge(label: 'Queued', tone: BadgeTone.warning, icon: Icons.cloud_upload_outlined)
              else
                StatusBadge.fromDeliveryStatus(stop.status),
            ],
          ),
          const SizedBox(height: 8),
          Text(stop.address, style: const TextStyle(color: Colors.white70, fontSize: 13.5)),
          const SizedBox(height: 6),

          // Items pill row
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: stop.items
                .map((i) => Chip(
                      backgroundColor: AppColors.riderBg,
                      side: const BorderSide(color: AppColors.riderBorder),
                      label: Text('${i.quantity}x ${i.name} (${i.unit})', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ))
                .toList(),
          ),

          if (stop.deliveryInstructions.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.info_outline, size: 15, color: AppColors.secondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    stop.deliveryInstructions,
                    style: const TextStyle(color: AppColors.secondary, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],

          if (stop.notDeliveredReason != null) ...[
            const SizedBox(height: 6),
            Text(
              'Reason: ${stop.notDeliveredReason}',
              style: const TextStyle(color: AppColors.danger, fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ],

          const SizedBox(height: 12),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'Open in Google Maps',
                onPressed: () => _openMaps(stop),
                icon: const Icon(Icons.navigation_outlined),
              ),
              const SizedBox(width: 8),
              if (canAct) ...[
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                    ),
                    onPressed: () => _confirmNotDelivered(stop),
                    child: const Text('Not Delivered'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => _confirmDelivered(stop),
                    icon: const Icon(Icons.check, size: 20),
                    label: const Text('Delivered'),
                  ),
                ),
              ] else if (_showTomorrow)
                const Expanded(
                  child: Text(
                    'Scheduled for tomorrow',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: Colors.white54, fontSize: 12.5),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
