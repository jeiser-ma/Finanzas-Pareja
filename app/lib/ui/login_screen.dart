import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/widgets.dart';
import 'status_views.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({
    super.key,
    required this.onSignIn,
    this.busy = false,
    this.error,
    this.onDismissError,
  });

  final VoidCallback onSignIn;
  final bool busy;
  final String? error;
  final VoidCallback? onDismissError;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AppPanel(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: AppColors.activeChipBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppColors.accentBlue.withValues(alpha: 0.45),
                          ),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 30,
                          color: AppColors.accentBlue,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'FINANZAS PERSONALES',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.eyebrow,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Finanzas Pareja',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.headerTitle,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Entrá con Google para gestionar tus cuentas, presupuestos y movimientos.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.muted,
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 20),
                      ErrorBanner(message: error!, onDismiss: onDismissError),
                    ],
                    const SizedBox(height: 22),
                    AppPrimaryButton(
                      label: busy ? 'Conectando…' : 'Continuar con Google',
                      icon: Icons.login_rounded,
                      busy: busy,
                      onPressed: onSignIn,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
