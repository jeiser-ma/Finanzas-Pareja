import 'package:flutter/painting.dart';

const List<String> memberPalette = [
  '#2563EB',
  '#EC4899',
  '#059669',
  '#D97706',
  '#7C3AED',
  '#DC2626',
];

/// Color estable por usuario, para que cada miembro se vea igual en el hogar.
String colorForUid(String uid) {
  var hash = 0;
  for (final unit in uid.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return memberPalette[hash % memberPalette.length];
}

Color colorFromHex(String hex, {Color fallback = const Color(0xFF2563EB)}) {
  final cleaned = hex.trim().replaceFirst('#', '');
  final value = int.tryParse(cleaned, radix: 16);
  if (cleaned.length != 6 || value == null) return fallback;
  return Color.fromARGB(
    255,
    (value >> 16) & 0xff,
    (value >> 8) & 0xff,
    value & 0xff,
  );
}
