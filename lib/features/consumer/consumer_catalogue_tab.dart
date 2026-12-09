import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/fade_slide_in.dart';
import '../../widgets/product_avatar.dart';
import '../../widgets/quantity_stepper.dart';

class ConsumerCatalogueTab extends StatefulWidget {
  final AppController app;
  final VoidCallback onSubscribed;

  const ConsumerCatalogueTab({
    super.key,
    required this.app,
    required this.onSubscribed,
  });

  @override
  State<ConsumerCatalogueTab> createState() => _ConsumerCatalogueTabState();
}

class _ConsumerCatalogueTabState extends State<ConsumerCatalogueTab> {
  bool _loading = true;
  String? _error;
  List<ProductModel> _products = [];
  String _selectedCategory = 'All';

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
      final res = await widget.app.api.get('/api/products');
      final list = ((res['products'] as List<dynamic>?) ?? [])
          .map((e) => ProductModel.fromJson(e as Map<String, dynamic>))
          .toList();
      if (mounted) setState(() => _products = list);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showSubscribeSheet(ProductModel product) async {
    int quantity = 1;
    String frequency = 'daily';
    final selectedWeekdays = <int>{1, 3, 5};
    DateTime startDate = DateTime.now().add(const Duration(days: 1));

    String fmt(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final ok = await showModalBottomSheet<bool>(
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
              Row(
                children: [
                  ProductAvatar(
                    category: product.category,
                    productName: product.name,
                    imageUrl: product.imageUrl,
                    size: 46,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Subscribe: ${product.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        Text('${product.unit} • ${AppFormatters.rupees(product.pricePaise)}', style: const TextStyle(color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Quantity per delivery', style: TextStyle(fontWeight: FontWeight.w600)),
                  QuantityStepper(value: quantity, onChanged: (v) => setModalState(() => quantity = v)),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Frequency', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'daily', label: Text('Daily')),
                  ButtonSegment(value: 'alternate', label: Text('Alternate')),
                  ButtonSegment(value: 'weekdays', label: Text('Weekdays')),
                ],
                selected: {frequency},
                onSelectionChanged: (s) => setModalState(() => frequency = s.first),
              ),
              if (frequency == 'weekdays') ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  children: const [
                    (1, 'Mon'), (2, 'Tue'), (3, 'Wed'), (4, 'Thu'), (5, 'Fri'), (6, 'Sat'), (7, 'Sun'),
                  ].map((d) {
                    final selected = selectedWeekdays.contains(d.$1);
                    return FilterChip(
                      label: Text(d.$2),
                      selected: selected,
                      onSelected: (v) {
                        setModalState(() {
                          if (v) {
                            selectedWeekdays.add(d.$1);
                          } else if (selectedWeekdays.length > 1) {
                            selectedWeekdays.remove(d.$1);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Start Date: ${AppFormatters.shortDate(fmt(startDate))}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: startDate,
                        firstDate: DateTime.now().add(const Duration(days: 1)),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                      );
                      if (picked != null) setModalState(() => startDate = picked);
                    },
                    child: const Text('Change'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () async {
                  try {
                    final res = await widget.app.api.post('/api/consumer/subscriptions', {
                      'productId': product.id,
                      'quantity': quantity,
                      'frequency': frequency,
                      'weekdays': selectedWeekdays.toList()..sort(),
                      'startDate': fmt(startDate),
                    });
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx, true);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text((res['message'] as String?) ?? 'Subscribed!')),
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
                    );
                  }
                },
                child: Text('Start Subscription (${AppFormatters.rupees(product.pricePaise * quantity)}/day)'),
              ),
            ],
          ),
        ),
      ),
    );

    if (ok == true) widget.onSubscribed();
  }

  Future<void> _addOneTimeAddon(ProductModel product) async {
    try {
      final res = await widget.app.api.post('/api/consumer/addons', {
        'productId': product.id,
        'quantity': 1,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((res['message'] as String?) ?? 'Add-on scheduled!')),
      );
      widget.onSubscribed();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return EmptyStateView(
        icon: Icons.error_outline,
        title: 'Failed to load catalogue',
        message: _error!,
        actionLabel: 'Retry',
        onAction: _load,
      );
    }

    final categories = ['All', ..._products.map((p) => p.category).toSet()];
    final filtered = _selectedCategory == 'All'
        ? _products
        : _products.where((p) => p.category == _selectedCategory).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final cat = categories[idx];
                return ChoiceChip(
                  label: Text(cat),
                  selected: _selectedCategory == cat,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              },
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final p = filtered[i];
                return FadeSlideIn(
                  index: i,
                  child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ProductAvatar(
                      category: p.category,
                      productName: p.name,
                      imageUrl: p.imageUrl,
                      size: 64,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text('${p.unit} • ${p.category}', style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                          if (p.description.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(p.description, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.royalGoldLight,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.royalGold.withValues(alpha: 0.45)),
                      ),
                      child: Text(
                        AppFormatters.rupees(p.pricePaise),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => _showSubscribeSheet(p),
                        child: const Text('Subscribe'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _addOneTimeAddon(p),
                        child: const Text('+1 Tomorrow'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
