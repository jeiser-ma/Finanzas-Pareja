import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum StatusPillTone { neutral, blue, income, expense }

/// Píldora de estado o etiqueta (`.budget-status-pill`, `.installment-pill`, `.mapeo-pill`).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.tone = StatusPillTone.neutral,
    this.uppercase = false,
  });

  final String label;
  final StatusPillTone tone;
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    final (bg, border, text) = switch (tone) {
      StatusPillTone.neutral => (
        AppColors.borderSubtle.withValues(alpha: 0.45),
        AppColors.placeholder.withValues(alpha: 0.35),
        AppColors.muted,
      ),
      StatusPillTone.blue => (
        AppColors.primaryDark.withValues(alpha: 0.22),
        AppColors.accentBlue.withValues(alpha: 0.45),
        AppColors.accentBlueSoft,
      ),
      StatusPillTone.income => (
        AppColors.incomeBg.withValues(alpha: 0.55),
        AppColors.income.withValues(alpha: 0.45),
        AppColors.incomeChipText,
      ),
      StatusPillTone.expense => (
        AppColors.expenseBg.withValues(alpha: 0.6),
        AppColors.expense.withValues(alpha: 0.45),
        AppColors.expenseChipText,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        uppercase ? label.toUpperCase() : label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: uppercase ? 0.4 : 0.2,
          color: text,
          height: 1.2,
        ),
      ),
    );
  }
}

/// Barra de progreso lineal (`.progress-track` + `.progress-fill`).
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({
    super.key,
    required this.progress,
    this.color = AppColors.accentBlue,
    this.height = 7,
  });

  final double progress;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(99),
      ),
      clipBehavior: Clip.antiAlias,
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: clamped,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
      ),
    );
  }
}
