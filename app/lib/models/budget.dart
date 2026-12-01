import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/domain_exception.dart';
import '../core/firestore_codec.dart';

/// Presupuesto en `households/{householdId}/budgets/{budgetId}`.
class Budget {
  const Budget({
    required this.id,
    required this.nombre,
    required this.monto,
    this.detalles = '',
    this.activo = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String nombre;
  final double monto;
  final String detalles;
  final bool activo;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Budget withId(String id) {
    return Budget(
      id: id,
      nombre: nombre,
      monto: monto,
      detalles: detalles,
      activo: activo,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory Budget.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Budget.fromMap(doc.id, dataOf(doc));
  }

  factory Budget.fromMap(String id, Map<String, dynamic> data) {
    return Budget(
      id: id,
      nombre: readString(data['nombre'], 'nombre'),
      monto: readDouble(data['monto'], 'monto'),
      detalles: readOptionalString(data['detalles'], 'detalles') ?? '',
      activo: data['activo'] == true,
      createdAt: readDate(data['createdAt']),
      updatedAt: readDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore({required bool isCreate}) {
    final trimmedName = nombre.trim();
    requireText(trimmedName, 'El nombre del presupuesto', max: 80);
    rejectNinguna(trimmedName, 'El presupuesto');
    if (!monto.isFinite || monto <= 0) {
      throw DomainException('El monto del presupuesto tiene que ser mayor a cero.');
    }
    final trimmedDetails = detalles.trim();
    if (trimmedDetails.length > 300) {
      throw DomainException('Los detalles del presupuesto admiten hasta 300 caracteres.');
    }
    return {
      'nombre': trimmedName,
      'monto': monto,
      'detalles': trimmedDetails,
      'activo': activo,
      if (isCreate) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
