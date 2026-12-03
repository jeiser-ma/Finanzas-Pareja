/// Formatea montos como `$ 25.000` o `$ 2.450,50` (estilo rioplatense).
String formatMoney(double amount, {String symbol = '\$', bool showSign = false}) {
  final negative = amount < 0;
  final abs = amount.abs();
  final rounded = (abs * 100).round();
  final whole = rounded ~/ 100;
  final cents = rounded % 100;

  final wholeStr = _groupThousands(whole);
  final valueStr = cents == 0
      ? wholeStr
      : '$wholeStr,${cents.toString().padLeft(2, '0')}';

  final prefix = negative
      ? '-$symbol '
      : showSign && rounded > 0
      ? '+$symbol '
      : '$symbol ';
  return '$prefix$valueStr';
}

String _groupThousands(int n) {
  final digits = n.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    if (i > 0 && remaining % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Parsea montos escritos con coma o punto decimal (ej. `25000`, `25.000,50`, `2450.5`).
double? parseMoneyInput(String raw) {
  var cleaned = raw.trim().replaceAll('\$', '').replaceAll(' ', '');
  if (cleaned.isEmpty) return null;

  final hasComma = cleaned.contains(',');
  final hasDot = cleaned.contains('.');

  if (hasComma && hasDot) {
    if (cleaned.lastIndexOf(',') > cleaned.lastIndexOf('.')) {
      cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
    } else {
      cleaned = cleaned.replaceAll(',', '');
    }
  } else if (hasComma) {
    cleaned = cleaned.replaceAll(',', '.');
  } else if (hasDot) {
    final parts = cleaned.split('.');
    if (parts.length > 2 ||
        (parts.length == 2 && parts[1].length == 3 && parts[0].isNotEmpty)) {
      cleaned = cleaned.replaceAll('.', '');
    }
  }

  final value = double.tryParse(cleaned);
  if (value == null || !value.isFinite) return null;
  return value;
}

/// Convierte un monto a texto editable limpio (sin separador de miles).
String formatEditableAmount(double amount) {
  if (amount == amount.roundToDouble()) {
    return amount.toInt().toString();
  }
  return amount.toStringAsFixed(2);
}
