import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../state/app_controller.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/info_banner.dart';
import '../../widgets/metric_tile.dart';
import '../../widgets/section_header.dart';

class AdminDemandTab extends StatefulWidget {
  final AppController app;

  const AdminDemandTab({super.key, required this.app});

  @override
  State<AdminDemandTab> createState() => _AdminDemandTabState();
}

class _AdminDemandTabState extends State<AdminDemandTab> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _demand;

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
      final res = await widget.app.api.get('/api/admin/demand');
      if (mounted) setState(() => _demand = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copyCsv() async {
    if (_demand == null) return;
    final products = (_demand!['products'] as List<dynamic>?) ?? [];
    final buf = StringBuffer('Date,Product,Unit,Quantity,ValueINR\n');
    for (final p in products) {
      final valInr = ((p['totalValuePaise'] as num).toInt() / 100).toStringAsFixed(2);
      buf.writeln('${_demand!['date']},"${p['name']}","${p['unit']}",${p['totalQuantity']},$valInr');
    }
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Demand sheet CSV copied to clipboard!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return EmptyStateView(
        icon: Icons.inventory_2_outlined,
        title: 'Could not load demand sheet',
        message: _error!,
        actionLabel: 'Retry',
        onAction: _load,
      );
    }

    final isLocked = _demand!['isLocked'] == true;
    final products = (_demand!['products'] as List<dynamic>?) ?? [];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          isLocked
              ? InfoBanner.success(
                  title: 'Demand Locked for ${_demand!['date']}',
                  message: 'Past ${_demand!['cutoffTime']} IST cutoff — procurement & packing numbers are final.',
                )
              : InfoBanner.info(
                  title: 'Live Demand Sheet for ${_demand!['date']}',
                  message: 'Updates in real time until ${_demand!['cutoffTime']} IST cutoff when consumers skip or add items.',
                ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: MetricTile(
                  label: 'Total Units',
                  value: '${_demand!['totalUnits']}',
                  icon: Icons.local_shipping_outlined,
                  subtitle: '${_demand!['stopCount']} delivery stops',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MetricTile(
                  label: 'Projected Value',
                  value: AppFormatters.rupees((_demand!['totalValuePaise'] as num?)?.toInt() ?? 0),
                  icon: Icons.currency_rupee,
                  accentColor: AppColors.secondary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),
          SectionHeader(
            title: 'Procurement & Packing Sheet',
            subtitle: 'Single source of truth synced with consumer skips & add-ons',
            trailing: OutlinedButton.icon(
              onPressed: _copyCsv,
              icon: const Icon(Icons.download, size: 16),
              label: const Text('Copy CSV'),
            ),
          ),
          const SizedBox(height: 10),

          if (products.isEmpty)
            const AppCard(child: Text('No demand scheduled for tomorrow.'))
          else
            for (final p in products)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Text((p['imageEmoji'] as String?) ?? '🥛', style: const TextStyle(fontSize: 26)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            Text(
                              '${p['unit']} • ${AppFormatters.rupees((p['pricePaise'] as num).toInt())}/unit',
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${p['totalQuantity']} units',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.primary),
                          ),
                          Text(
                            AppFormatters.rupees((p['totalValuePaise'] as num).toInt()),
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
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
