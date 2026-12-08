import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';

class AdminProductsTab extends StatefulWidget {
  final AppController app;

  const AdminProductsTab({super.key, required this.app});

  @override
  State<AdminProductsTab> createState() => _AdminProductsTabState();
}

class _AdminProductsTabState extends State<AdminProductsTab> {
  bool _loading = true;
  List<ProductModel> _products = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await widget.app.api.get('/api/admin/products');
      final list = ((res['products'] as List<dynamic>?) ?? [])
          .map((e) => ProductModel.fromJson(e as Map<String, dynamic>))
          .toList();
      if (mounted) setState(() => _products = list);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openProductDialog([ProductModel? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final unitCtrl = TextEditingController(text: existing?.unit ?? '500 ml');
    final priceCtrl = TextEditingController(
      text: existing != null ? (existing.pricePaise ~/ 100).toString() : '60',
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Product' : 'Edit Product'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Product Name')),
              const SizedBox(height: 10),
              TextField(controller: unitCtrl, decoration: const InputDecoration(labelText: 'Unit (e.g. 500 ml, 200 g)')),
              const SizedBox(height: 10),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Price (₹)', prefixText: '₹ '),
              ),
              const SizedBox(height: 10),
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true) return;

    final pricePaise = (int.tryParse(priceCtrl.text.trim()) ?? 0) * 100;
    if (existing == null) {
      await widget.app.api.post('/api/admin/products', {
        'name': nameCtrl.text.trim(),
        'unit': unitCtrl.text.trim(),
        'pricePaise': pricePaise,
        'description': descCtrl.text.trim(),
      });
    } else {
      await widget.app.api.patch('/api/admin/products/${existing.id}', {
        'name': nameCtrl.text.trim(),
        'unit': unitCtrl.text.trim(),
        'pricePaise': pricePaise,
        'description': descCtrl.text.trim(),
      });
    }
    await _load();
  }

  Future<void> _toggleActive(ProductModel p, bool active) async {
    await widget.app.api.patch('/api/admin/products/${p.id}', {'isActive': active});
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
            title: 'Product Catalogue (${_products.length})',
            subtitle: 'Add, edit pricing, or toggle availability',
            trailing: ElevatedButton.icon(
              onPressed: () => _openProductDialog(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add'),
            ),
          ),
          const SizedBox(height: 12),
          for (final p in _products)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                onTap: () => _openProductDialog(p),
                child: Row(
                  children: [
                    Text(p.imageEmoji, style: const TextStyle(fontSize: 26)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            '${p.unit} • ${AppFormatters.rupees(p.pricePaise)}',
                            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: p.isActive,
                      onChanged: (v) => _toggleActive(p, v),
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
