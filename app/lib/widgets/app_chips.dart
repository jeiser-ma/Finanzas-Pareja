import 'package:flutter/material.dart';

import '../core/colors.dart';
import '../theme/app_colors.dart';

enum AppChipTone { neutral, income, expense }

/// Chip seleccionable equivalente a `.chip` (`.income`, `.expense`, compacto).
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.active = false,
    this.tone = AppChipTone.neutral,
    this.compact = false,
    this.onTap,
  });

  final String label;
  final bool active;
  final AppChipTone tone;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, border, text) = _colors();
    return Material(
      color: bg,
      shape: StadiumBorder(side: BorderSide(color: border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: compact
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 5)
              : const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: compact ? 11 : 13,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: text,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }

  (Color, Color, Color) _colors() {
    if (!active) {
      return (AppColors.chipBg, AppColors.border, AppColors.textSecondary);
    }
    return switch (tone) {
      AppChipTone.neutral => (
        AppColors.activeChipBg,
        AppColors.accentBlue,
        Colors.white,
      ),
      AppChipTone.income => (
        AppColors.incomeBg,
        AppColors.income,
        AppColors.incomeChipText,
      ),
      AppChipTone.expense => (
        AppColors.expenseBg,
        AppColors.expense,
        AppColors.expenseChipText,
      ),
    };
  }
}

/// Chip de usuario con avatar circular y color propio (equivalente a `.chip-user`).
class UserChip extends StatelessWidget {
  const UserChip({
    super.key,
    required this.nombre,
    required this.colorHex,
    this.avatarUrl,
    this.active = false,
    this.onTap,
  });

  final String nombre;
  final String colorHex;
  final String? avatarUrl;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final baseColor = colorFromHex(colorHex);
    final bg = Color.lerp(
      AppColors.chipBg,
      baseColor,
      active ? 0.34 : 0.14,
    )!;
    final border = Color.lerp(
      AppColors.bg,
      baseColor,
      active ? 0.82 : 0.45,
    )!;
    final avatarBg = Color.lerp(AppColors.bg, baseColor, 0.75)!;
    final initial = nombre.trim().isEmpty ? '?' : nombre.trim()[0].toUpperCase();

    return Opacity(
      opacity: active ? 1 : 0.88,
      child: Material(
        color: bg,
        shape: StadiumBorder(side: BorderSide(color: border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 11, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 10,
                  backgroundColor: avatarBg,
                  backgroundImage:
                      (avatarUrl != null && avatarUrl!.isNotEmpty)
                          ? NetworkImage(avatarUrl!)
                          : null,
                  child: (avatarUrl == null || avatarUrl!.isEmpty)
                      ? Text(
                          initial,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 6),
                Text(
                  nombre,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
