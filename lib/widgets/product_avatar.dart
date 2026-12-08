import 'dart:convert';
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

/// Reusable Royal-framed product thumbnail widget.
/// Supports Admin-uploaded base64 data URIs, HTTPS URLs, and bundled studio photos.
class ProductAvatar extends StatelessWidget {
  final String category;
  final String? productName;
  final String? imageUrl;
  final double size;

  const ProductAvatar({
    super.key,
    required this.category,
    this.productName,
    this.imageUrl,
    this.size = 52,
  });

  @override
  Widget build(BuildContext context) {
    final fallbackAsset = _resolveAssetPath('${category.toLowerCase()} ${(productName ?? '').toLowerCase()}');

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: _buildImage(fallbackAsset),
    );
  }

  Widget _buildImage(String fallbackAsset) {
    final url = (imageUrl ?? '').trim();

    if (url.startsWith('data:image/') && url.contains(',')) {
      try {
        final bytes = base64Decode(url.split(',').last);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _assetFallback(fallbackAsset),
        );
      } catch (_) {
        return _assetFallback(fallbackAsset);
      }
    }

    if (url.startsWith('http://') || url.startsWith('https://')) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _assetFallback(fallbackAsset),
      );
    }

    return _assetFallback(fallbackAsset);
  }

  Widget _assetFallback(String assetPath) {
    return Image.asset(
      assetPath,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const Icon(
        Icons.water_drop_rounded,
        color: AppColors.primary,
        size: 24,
      ),
    );
  }

  String _resolveAssetPath(String key) {
    if (key.contains('gir') || key.contains('a2') || key.contains('glass')) {
      return 'assets/images/a2_gir.jpg';
    }
    if (key.contains('buffalo')) {
      return 'assets/images/buffalo_milk.jpg';
    }
    if (key.contains('curd')) {
      return 'assets/images/curd.jpg';
    }
    if (key.contains('paneer')) {
      return 'assets/images/paneer.jpg';
    }
    if (key.contains('ghee')) {
      return 'assets/images/ghee.jpg';
    }
    if (key.contains('butter') && !key.contains('buttermilk')) {
      return 'assets/images/butter.jpg';
    }
    if (key.contains('chaas') || key.contains('buttermilk') || key.contains('beverage')) {
      return 'assets/images/buttermilk.jpg';
    }
    return 'assets/images/cow_milk.jpg';
  }
}
