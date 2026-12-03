import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Contenedor base equivalente a `.panel` en `Styles.html`.
class AppPanel extends StatelessWidget {
  const AppPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 20,
    this.backgroundColor = AppColors.card,
    this.borderColor = AppColors.border,
    this.leftAccentColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color backgroundColor;
  final Color borderColor;
  final Color? leftAccentColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor),
    );

    Widget content = Padding(padding: padding, child: child);

    if (leftAccentColor != null) {
      content = Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: leftAccentColor!, width: 3),
          ),
        ),
        child: content,
      );
    }

    return Material(
      color: backgroundColor,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}
