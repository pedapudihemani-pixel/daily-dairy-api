import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

/// Reusable Royal Ivory canvas with subtle emerald & champagne-gold bubble accents.
/// Used across Consumer and Rider shells for a cohesive, refined brand backdrop.
class RoyalBackground extends StatelessWidget {
  final Widget child;

  const RoyalBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: ColoredBox(color: AppColors.surfaceBg),
        ),
        const Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _SubtleRoyalBubblesPainter()),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

class _SubtleRoyalBubblesPainter extends CustomPainter {
  const _SubtleRoyalBubblesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final emeraldSoft = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.038)
      ..style = PaintingStyle.fill;

    final goldSoft = Paint()
      ..color = AppColors.royalGold.withValues(alpha: 0.085)
      ..style = PaintingStyle.fill;

    final goldRing = Paint()
      ..color = AppColors.royalGold.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    // Top-right soft gold & ring bubble
    canvas.drawCircle(Offset(size.width * 0.94, size.height * 0.08), 64, goldSoft);
    canvas.drawCircle(Offset(size.width * 0.86, size.height * 0.14), 26, goldRing);

    // Mid-left emerald & gold pair
    canvas.drawCircle(Offset(size.width * 0.04, size.height * 0.44), 56, emeraldSoft);
    canvas.drawCircle(Offset(size.width * 0.11, size.height * 0.49), 20, goldSoft);

    // Bottom-right & bottom-left subtle anchors
    canvas.drawCircle(Offset(size.width * 0.92, size.height * 0.86), 72, emeraldSoft);
    canvas.drawCircle(Offset(size.width * 0.84, size.height * 0.91), 32, goldRing);
    canvas.drawCircle(Offset(size.width * 0.10, size.height * 0.92), 48, goldSoft);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
