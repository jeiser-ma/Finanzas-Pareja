import 'package:cloud_firestore/cloud_firestore.dart';

import 'domain_exception.dart';

final RegExp isoDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

bool isIsoDate(String value) => isoDatePattern.hasMatch(value);

Map<String, dynamic> dataOf(DocumentSnapshot<Map<String, dynamic>> doc) {
  final data = doc.data();
  if (data == null) {
    throw DomainException('El documento ${doc.reference.path} no tiene datos.');
  }
  return data;
}

DateTime? readDate(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  throw DomainException('Fecha de auditoría inválida.');
}

double readDouble(dynamic value, String field) {
  if (value is num) return value.toDouble();
  throw DomainException('El campo $field debe ser numérico.');
}

int? readOptionalInt(dynamic value, String field) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num && value == value.roundToDouble()) return value.toInt();
  throw DomainException('El campo $field debe ser un entero.');
}

String readString(dynamic value, String field) {
  if (value is String) return value;
  throw DomainException('El campo $field debe ser texto.');
}

String? readOptionalString(dynamic value, String field) {
  if (value == null) return null;
  if (value is String) return value;
  throw DomainException('El campo $field debe ser texto.');
}

List<String> readStringList(dynamic value, String field) {
  if (value is! List) {
    throw DomainException('El campo $field debe ser una lista.');
  }
  final result = <String>[];
  for (final item in value) {
    if (item is! String) {
      throw DomainException('El campo $field contiene un valor que no es texto.');
    }
    result.add(item);
  }
  return result;
}

Map<String, dynamic> readMap(dynamic value, String field) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  throw DomainException('El campo $field debe ser un mapa.');
}

String? blankToNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed;
}

void requireText(String value, String label, {required int max, int min = 1}) {
  final length = value.trim().length;
  if (length < min || length > max) {
    throw DomainException('$label debe tener entre $min y $max caracteres.');
  }
}

void rejectNinguna(String value, String label) {
  if (value.trim().toLowerCase() == 'ninguna') {
    throw DomainException('$label no puede llamarse Ninguna.');
  }
}
