import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/firestore_codec.dart';

/// Documento único `households/{householdId}/config/general`.
class HouseholdConfig {
  const HouseholdConfig({
    required this.categorias,
    required this.subcategorias,
    required this.tiposMovimiento,
    this.updatedAt,
  });

  static const List<String> defaultCategorias = [
    'Alimentación',
    'Transporte',
    'Hogar',
    'Impuestos',
  ];

  static const List<String> defaultSubcategorias = [
    'Supermercado',
    'Combustible',
    'Bancarios',
  ];

  static const List<String> defaultTiposMovimiento = [
    'Gasto',
    'Ingreso',
    'Transferencia',
    'Pago Tarjeta',
  ];

  final List<String> categorias;
  final List<String> subcategorias;
  final List<String> tiposMovimiento;
  final DateTime? updatedAt;

  factory HouseholdConfig.initial() {
    return const HouseholdConfig(
      categorias: defaultCategorias,
      subcategorias: defaultSubcategorias,
      tiposMovimiento: defaultTiposMovimiento,
    );
  }

  factory HouseholdConfig.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return HouseholdConfig.fromMap(dataOf(doc));
  }

  factory HouseholdConfig.fromMap(Map<String, dynamic> data) {
    return HouseholdConfig(
      categorias: readStringList(data['categorias'], 'categorias'),
      subcategorias: readStringList(data['subcategorias'], 'subcategorias'),
      tiposMovimiento: readStringList(data['tiposMovimiento'], 'tiposMovimiento'),
      updatedAt: readDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'categorias': categorias,
      'subcategorias': subcategorias,
      'tiposMovimiento': tiposMovimiento,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
