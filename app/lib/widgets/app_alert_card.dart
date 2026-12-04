import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'app_panel.dart';

enum AppAlertType { info, warning, error, success }

/// Card o alerta informativa reutilizable con estilos consistentes
/// (Info - azul, Warning - naranja/ámbar, Error - rojo, Success - verde)
/// inspirada en el "Resumen del ciclo" del modal de pagos de tarjeta.
class AppAlertCard extends StatelessWidget {
  const AppAlertCard({
    super.key,
    required this.title,
    required this.child,
    this.type = AppAlertType.info,
    this.icon,
    this.padding = const EdgeInsets.all(14),
    this.backgroundColor,
    this.borderColor,
    this.iconColor,
  });

  final String title;
  final Widget child;
  final AppAlertType type;
  final IconData? icon;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? iconColor;

  Color get _defaultColor {
    switch (type) {
      case AppAlertType.info:
        return AppColors.accentBlue;
      case AppAlertType.warning:
        return AppColors.warningText;
      case AppAlertType.error:
        return AppColors.expense;
      case AppAlertType.success:
        return AppColors.incomeText;
    }
  }

  Color get _defaultBgColor {
    switch (type) {
      case AppAlertType.info:
        return AppColors.accentBlue.withValues(alpha: 0.07);
      case AppAlertType.warning:
        return AppColors.warningText.withValues(alpha: 0.07);
      case AppAlertType.error:
        return AppColors.expense.withValues(alpha: 0.07);
      case AppAlertType.success:
        return AppColors.incomeCardBg;
    }
  }

  Color get _defaultBorderColor {
    switch (type) {
      case AppAlertType.info:
        return AppColors.accentBlue.withValues(alpha: 0.35);
      case AppAlertType.warning:
        return AppColors.warningBorder;
      case AppAlertType.error:
        return AppColors.expense.withValues(alpha: 0.35);
      case AppAlertType.success:
        return AppColors.incomeBorder;
    }
  }

  IconData get _defaultIcon {
    switch (type) {
      case AppAlertType.info:
        return Icons.info_outline_rounded;
      case AppAlertType.warning:
        return Icons.warning_amber_rounded;
      case AppAlertType.error:
        return Icons.error_outline_rounded;
      case AppAlertType.success:
        return Icons.check_circle_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = iconColor ?? _defaultColor;
    final bg = backgroundColor ?? _defaultBgColor;
    final border = borderColor ?? _defaultBorderColor;
    final icn = icon ?? _defaultIcon;

    return AppPanel(
      padding: padding,
      backgroundColor: bg,
      borderColor: border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icn, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.muted.copyWith(
                    color: type == AppAlertType.warning
                        ? AppColors.warningText
                        : type == AppAlertType.success
                        ? AppColors.incomeText
                        : null,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
