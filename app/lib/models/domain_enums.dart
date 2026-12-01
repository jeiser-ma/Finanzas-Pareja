import '../core/domain_exception.dart';

enum AccountType {
  activo('Activo'),
  pasivo('Pasivo');

  const AccountType(this.firestoreValue);
  final String firestoreValue;

  static AccountType parse(String raw) => _parse(
    AccountType.values,
    raw,
    (value) => value.firestoreValue,
    'Tipo de cuenta desconocido: $raw',
  );
}

enum MovementType {
  ingreso('Ingreso'),
  gasto('Gasto'),
  transferencia('Transferencia'),
  pagoTarjeta('Pago Tarjeta');

  const MovementType(this.firestoreValue);
  final String firestoreValue;

  static MovementType parse(String raw) => _parse(
    MovementType.values,
    raw,
    (value) => value.firestoreValue,
    'Tipo de movimiento desconocido: $raw',
  );
}

enum MovementSource {
  manual('manual'),
  gmail('gmail');

  const MovementSource(this.firestoreValue);
  final String firestoreValue;

  static MovementSource parse(String raw) => _parse(
    MovementSource.values,
    raw,
    (value) => value.firestoreValue,
    'Origen de movimiento desconocido: $raw',
  );
}

enum HouseholdRole {
  owner('owner'),
  member('member');

  const HouseholdRole(this.firestoreValue);
  final String firestoreValue;

  static HouseholdRole parse(String raw) => _parse(
    HouseholdRole.values,
    raw,
    (value) => value.firestoreValue,
    'Rol de hogar desconocido: $raw',
  );
}

T _parse<T>(
  List<T> values,
  String raw,
  String Function(T value) label,
  String message,
) {
  for (final value in values) {
    if (label(value) == raw) return value;
  }
  throw DomainException(message);
}
