import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

/// Clean modern surface canvas (Country Delight / Blinkit style — no bubble clutter).
class RoyalBackground extends StatelessWidget {
  final Widget child;

  const RoyalBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surfaceBg,
      child: child,
    );
  }
}
