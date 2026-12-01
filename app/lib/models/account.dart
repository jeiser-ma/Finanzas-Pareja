import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/domain_exception.dart';
import '../core/firestore_codec.dart';
import 'domain_enums.dart';

/// Cuenta en `households/{householdId}/accounts/{accountId}`.
class Account {
  const Account({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.titularUids,
    this.banco,
    this.cardNro = '',
    this.diaCierre,
    this.activa = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String nombre;
  final AccountType tipo;
  final String? banco;
  final List<String> titularUids;
  final String cardNro;
  final int? diaCierre;
  final bool activa;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Account withId(String id) {
    return Account(
      id: id,
      nombre: nombre,
      tipo: tipo,
      banco: banco,
      titularUids: titularUids,
      cardNro: cardNro,
      diaCierre: diaCierre,
      activa: activa,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory Account.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Account.fromMap(doc.id, dataOf(doc));
  }

  factory Account.fromMap(String id, Map<String, dynamic> data) {
    return Account(
      id: id,
      nombre: readString(data['nombre'], 'nombre'),
      tipo: AccountType.parse(readString(data['tipo'], 'tipo')),
      banco: readOptionalString(data['banco'], 'banco'),
      titularUids: readStringList(data['titularUids'], 'titularUids'),
      cardNro: readOptionalString(data['cardNro'], 'cardNro') ?? '',
      diaCierre: readOptionalInt(data['diaCierre'], 'diaCierre'),
      activa: data['activa'] != false,
      createdAt: readDate(data['createdAt']),
      updatedAt: readDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore({required bool isCreate}) {
    final trimmedName = nombre.trim();
    requireText(trimmedName, 'El nombre de la cuenta', max: 80);
    rejectNinguna(trimmedName, 'La cuenta');
    final trimmedBank = blankToNull(banco);
    if (trimmedBank != null && trimmedBank.length > 80) {
      throw DomainException('El banco debe tener hasta 80 caracteres.');
    }
    if (cardNro.isNotEmpty && !RegExp(r'^\d{4}$').hasMatch(cardNro)) {
      throw DomainException(
        'El número de tarjeta son los últimos 4 dígitos, o queda vacío.',
      );
    }
    if (tipo == AccountType.pasivo) {
      final closeDay = diaCierre;
      if (closeDay != null && (closeDay < 1 || closeDay > 31)) {
        throw DomainException('El día de cierre tiene que estar entre 1 y 31.');
      }
    } else if (diaCierre != null) {
      throw DomainException('Solo las cuentas pasivo tienen día de cierre.');
    }
    return {
      'nombre': trimmedName,
      'tipo': tipo.firestoreValue,
      'banco': trimmedBank,
      'titularUids': titularUids,
      'cardNro': cardNro,
      'diaCierre': tipo == AccountType.pasivo ? diaCierre : null,
      'activa': activa,
      if (isCreate) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
