import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

/// Reusable Royal confirmation dialog for signing out across Consumer and Rider flows.
Future<void> showConfirmLogoutDialog(
  BuildContext context, {
  required Future<void> Function() onConfirm,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.dangerBg,
              borderRadius: BorderRadius.circular(AppTheme.radius),
            ),
            child: const Icon(Icons.logout_rounded, color: AppColors.danger, size: 20),
          ),
          const SizedBox(width: 10),
          const Text(
            'Sign Out',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      content: const Text(
        'Are you sure you want to sign out of your Daily Dairy account?',
        style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary, height: 1.4),
      ),
      actions: [
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(88, 42),
            side: const BorderSide(color: AppColors.borderStrong),
            foregroundColor: AppColors.textPrimary,
          ),
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(96, 42),
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Sign Out'),
        ),
      ],
    ),
  );

  if (confirmed == true) {
    await onConfirm();
  }
}
