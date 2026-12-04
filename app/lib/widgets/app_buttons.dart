import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum AppIconButtonTone { neutral, edit, clone, danger }

/// Botón cuadrado con ícono (`.icon-btn`, `.action-edit`, `.action-clone`, `.danger`).
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.tone = AppIconButtonTone.neutral,
    this.size = 38,
    this.iconSize = 19,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final AppIconButtonTone tone;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (tone) {
      AppIconButtonTone.neutral => (
        AppColors.cardSurface,
        AppColors.border,
        AppColors.muted,
      ),
      AppIconButtonTone.edit => (
        AppColors.editBg,
        AppColors.editBorder,
        AppColors.accentBlue,
      ),
      AppIconButtonTone.clone => (
        AppColors.cloneBg,
        AppColors.cloneBorder,
        AppColors.clone,
      ),
      AppIconButtonTone.danger => (
        AppColors.dangerBg,
        AppColors.dangerBorder,
        AppColors.expense,
      ),
    };

    final button = Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: iconSize,
            color: onPressed == null ? fg.withValues(alpha: 0.4) : fg,
          ),
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// Botón primario azul (`.primary`).
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(shape: const StadiumBorder()),
      onPressed: busy ? null : onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: Colors.white,
              ),
            )
          else if (icon != null)
            Icon(icon, size: 18),
          if (busy || icon != null) const SizedBox(width: 8),
          Text(label),
        ],
      ),
    );
  }
}

/// Botón secundario oscuro (`.secondary`).
class AppSecondaryButton extends StatelessWidget {
  const AppSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 17), const SizedBox(width: 6)],
          Text(label),
        ],
      ),
    );
  }
}
