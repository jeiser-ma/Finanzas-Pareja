import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/widgets.dart';

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message, this.onDismiss});

  final String message;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return AppPanel(
      radius: 14,
      backgroundColor: AppColors.dangerBg,
      borderColor: AppColors.dangerBorder,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: AppColors.expense, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.expenseChipText,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ),
          if (onDismiss != null)
            IconButton(
              tooltip: 'Cerrar',
              onPressed: onDismiss,
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.close,
                color: AppColors.expenseChipText,
                size: 18,
              ),
            ),
        ],
      ),
    );
  }
}

class SplashView extends StatelessWidget {
  const SplashView({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AppPanel(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.accentBlue,
                    backgroundColor: AppColors.borderSubtle,
                  ),
                ),
                const SizedBox(height: 14),
                Text(message, style: AppTextStyles.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RecoveryView extends StatelessWidget {
  const RecoveryView({
    super.key,
    required this.message,
    required this.onRetry,
    required this.onSignOut,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ErrorBanner(message: message),
                const SizedBox(height: 16),
                AppPrimaryButton(label: 'Reintentar', onPressed: onRetry),
                const SizedBox(height: 10),
                AppSecondaryButton(label: 'Cerrar sesión', onPressed: onSignOut),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
