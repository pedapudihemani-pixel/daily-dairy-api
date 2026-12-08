import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

enum BadgeTone { success, warning, danger, info, neutral }

class StatusBadge extends StatelessWidget {
  final String label;
  final BadgeTone tone;
  final IconData? icon;

  const StatusBadge({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  factory StatusBadge.fromDeliveryStatus(String status) {
    switch (status) {
      case 'delivered':
        return const StatusBadge(
          label: 'Delivered',
          tone: BadgeTone.success,
          icon: Icons.check_circle_outline,
        );
      case 'skipped':
        return const StatusBadge(
          label: 'Skipped',
          tone: BadgeTone.warning,
          icon: Icons.event_busy_outlined,
        );
      case 'not_delivered':
        return const StatusBadge(
          label: 'Not Delivered',
          tone: BadgeTone.danger,
          icon: Icons.cancel_outlined,
        );
      case 'pending':
      default:
        return const StatusBadge(
          label: 'Pending',
          tone: BadgeTone.info,
          icon: Icons.schedule,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (tone) {
      BadgeTone.success => (AppColors.success, AppColors.successBg),
      BadgeTone.warning => (AppColors.warning, AppColors.warningBg),
      BadgeTone.danger => (AppColors.danger, AppColors.dangerBg),
      BadgeTone.info => (AppColors.info, AppColors.infoBg),
      BadgeTone.neutral => (AppColors.textSecondary, const Color(0xFFECEFE9)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.28), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
