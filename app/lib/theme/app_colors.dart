import 'package:flutter/material.dart';

/// Paleta exacta del diseño oscuro de App Scripts (`Styles.html`).
abstract final class AppColors {
  // Superficies base
  static const Color bg = Color(0xFF0F172A);
  static const Color bgTranslucent = Color(0xF50F172A);
  static const Color card = Color(0xFF172236);
  static const Color cardSurface = Color(0xFF1E293B);
  static const Color chipBg = Color(0xFF111C30);
  static const Color border = Color(0xFF29374D);
  static const Color borderSubtle = Color(0xFF334155);

  // Texto
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color textStrong = Color(0xFFE2E8F0);
  static const Color muted = Color(0xFF94A3B8);
  static const Color placeholder = Color(0xFF64748B);

  // Acentos
  static const Color primary = Color(0xFF3B82F6);
  static const Color primaryDark = Color(0xFF2563EB);
  static const Color accentBlue = Color(0xFF60A5FA);
  static const Color accentBlueSoft = Color(0xFF93C5FD);
  static const Color activeChipBg = Color(0xFF1D3558);
  static const Color activeTabBg = Color(0xFF263852);

  // Ingresos (verde emerald)
  static const Color income = Color(0xFF34D399);
  static const Color incomeText = Color(0xFF6EE7B7);
  static const Color incomeChipText = Color(0xFFA7F3D0);
  static const Color incomeBg = Color(0xFF064E3B);
  static const Color incomeCardBg = Color(0x8C022C22);
  static const Color incomeBorder = Color(0x80065F46);

  // Gastos / peligro (rosa rose)
  static const Color expense = Color(0xFFFB7185);
  static const Color expenseText = Color(0xFFFDA4AF);
  static const Color expenseChipText = Color(0xFFFECDD3);
  static const Color expenseBg = Color(0xFF4C1727);
  static const Color expenseCardBg = Color(0x8C4C0519);
  static const Color expenseBorder = Color(0x809F1239);
  static const Color dangerBg = Color(0xFF3B1725);
  static const Color dangerBorder = Color(0xFF6B263B);

  // Acciones secundarias
  static const Color editBg = Color(0xFF172A4A);
  static const Color editBorder = Color(0xFF254E8A);
  static const Color clone = Color(0xFFFB923C);
  static const Color cloneBg = Color(0xFF3B2012);
  static const Color cloneBorder = Color(0xFF7C3A16);

  // Alerta / advertencia
  static const Color warningText = Color(0xFFFDE68A);
  static const Color warningBorder = Color(0x66B45309);
}
