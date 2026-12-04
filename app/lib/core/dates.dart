/// Helpers de fecha ISO (`YYYY-MM-DD`) sin corrimientos de zona horaria.
String toIsoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String todayIso() => toIsoDate(DateTime.now());

DateTime? parseIsoDate(String? iso) {
  if (iso == null || iso.length != 10) return null;
  final parts = iso.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// Convierte `YYYY-MM-DD` a `DD/MM/YYYY` para mostrar en UI.
String formatDisplayDate(String iso) {
  final parts = iso.split('-');
  if (parts.length != 3) return iso;
  return '${parts[2]}/${parts[1]}/${parts[0]}';
}

DateTime addMonths(String isoDate, int months) {
  final dt = parseIsoDate(isoDate) ?? DateTime.now();
  var year = dt.year;
  var month = dt.month + months;
  while (month > 12) {
    month -= 12;
    year++;
  }
  var day = dt.day;
  final lastDayOfMonth = DateTime(year, month + 1, 0).day;
  if (day > lastDayOfMonth) {
    day = lastDayOfMonth;
  }
  return DateTime(year, month, day);
}

String addMonthsIso(String isoDate, int months) {
  return toIsoDate(addMonths(isoDate, months));
}
