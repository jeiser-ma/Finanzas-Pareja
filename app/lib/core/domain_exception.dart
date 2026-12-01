/// Error de datos o de una regla de negocio que la interfaz puede mostrar tal cual.
class DomainException implements Exception {
  DomainException(this.message);

  final String message;

  @override
  String toString() => message;
}
