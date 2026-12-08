import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

/// Reusable Royal-framed product thumbnail widget.
/// Renders bundled studio product imagery with an 8px border radius and
/// falls back gracefully to a category icon for custom admin-created SKUs.
class ProductAvatar extends StatelessWidget {
  final String category;
  final String? productName;
  final double size;

  const ProductAvatar({
    super.key,
    required this.category,
    this.productName,
    this.size = 52,
  });

  @override
  Widget build(BuildContext context) {
    final assetPath = _resolveAssetPath('${category.toLowerCase()} ${(productName ?? '').toLowerCase()}');

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        assetPath,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(
          Icons.water_drop_rounded,
          color: AppColors.primary,
          size: 24,
        ),
      ),
    );
  }

  String _resolveAssetPath(String key) {
    if (key.contains('gir') || key.contains('a2') || key.contains('glass')) {
      return 'assets/images/a2_gir.png';
    }
    if (key.contains('buffalo')) {
      return 'assets/images/buffalo_milk.png';
    }
    if (key.contains('curd')) {
      return 'assets/images/curd.png';
    }
    if (key.contains('paneer')) {
      return 'assets/images/paneer.png';
    }
    if (key.contains('ghee')) {
      return 'assets/images/ghee.png';
    }
    if (key.contains('butter') && !key.contains('buttermilk')) {
      return 'assets/images/butter.png';
    }
    if (key.contains('chaas') || key.contains('buttermilk') || key.contains('beverage')) {
      return 'assets/images/buttermilk.png';
    }
    return 'assets/images/cow_milk.png';
  }
}
