import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class InfoBanner extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final Color fgColor;
  final Color bgColor;
  final Widget? trailing;

  const InfoBanner({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    required this.fgColor,
    required this.bgColor,
    this.trailing,
  });

  factory InfoBanner.warning({
    required String title,
    required String message,
    Widget? trailing,
  }) =>
      InfoBanner(
        title: title,
        message: message,
        icon: Icons.warning_amber_rounded,
        fgColor: const Color(0xFF92400E),
        bgColor: AppColors.warningBg,
        trailing: trailing,
      );

  factory InfoBanner.danger({
    required String title,
    required String message,
    Widget? trailing,
  }) =>
      InfoBanner(
        title: title,
        message: message,
        icon: Icons.lock_clock_outlined,
        fgColor: const Color(0xFF991B1B),
        bgColor: AppColors.dangerBg,
        trailing: trailing,
      );

  factory InfoBanner.info({
    required String title,
    required String message,
    Widget? trailing,
  }) =>
      InfoBanner(
        title: title,
        message: message,
        icon: Icons.schedule_outlined,
        fgColor: const Color(0xFF1E40AF),
        bgColor: AppColors.infoBg,
        trailing: trailing,
      );

  factory InfoBanner.success({
    required String title,
    required String message,
    Widget? trailing,
  }) =>
      InfoBanner(
        title: title,
        message: message,
        icon: Icons.check_circle_outline,
        fgColor: AppColors.primaryDark,
        bgColor: AppColors.successBg,
        trailing: trailing,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fgColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fgColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: fgColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: TextStyle(
                    color: fgColor.withValues(alpha: 0.9),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}
