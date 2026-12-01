import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/domain_exception.dart';
import '../core/firestore_codec.dart';

/// Regla de `households/{householdId}/concept_rules/{ruleId}`.
class ConceptRule {
  const ConceptRule({
    required this.id,
    required this.clave,
    this.categoria,
    this.subcategoria,
    this.presupuestoId,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String clave;
  final String? categoria;
  final String? subcategoria;
  final String? presupuestoId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  ConceptRule withId(String id) {
    return ConceptRule(
      id: id,
      clave: clave,
      categoria: categoria,
      subcategoria: subcategoria,
      presupuestoId: presupuestoId,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory ConceptRule.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return ConceptRule.fromMap(doc.id, dataOf(doc));
  }

  factory ConceptRule.fromMap(String id, Map<String, dynamic> data) {
    return ConceptRule(
      id: id,
      clave: readString(data['clave'], 'clave').trim().toUpperCase(),
      categoria: blankToNull(readOptionalString(data['categoria'], 'categoria')),
      subcategoria: blankToNull(
        readOptionalString(data['subcategoria'], 'subcategoria'),
      ),
      presupuestoId: blankToNull(
        readOptionalString(data['presupuestoId'], 'presupuestoId'),
      ),
      createdAt: readDate(data['createdAt']),
      updatedAt: readDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore({required bool isCreate}) {
    final normalized = clave.trim().toUpperCase();
    requireText(normalized, 'La clave', max: 80, min: 3);
    final trimmedCategoria = blankToNull(categoria);
    final trimmedSubcategoria = blankToNull(subcategoria);
    if (trimmedCategoria != null && trimmedCategoria.length > 80) {
      throw DomainException('La categoría admite hasta 80 caracteres.');
    }
    if (trimmedSubcategoria != null && trimmedSubcategoria.length > 80) {
      throw DomainException('La subcategoría admite hasta 80 caracteres.');
    }
    final budgetId = blankToNull(presupuestoId);
    if (budgetId != null && budgetId.length > 80) {
      throw DomainException('El presupuesto admite hasta 80 caracteres.');
    }
    return {
      'clave': normalized,
      'categoria': trimmedCategoria,
      'subcategoria': trimmedSubcategoria,
      'presupuestoId': budgetId,
      if (isCreate) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Prioriza la clave más larga, que es la coincidencia más específica.
  static ConceptRule? match(List<ConceptRule> rules, String concepto) {
    final upper = concepto.toUpperCase();
    if (upper.trim().isEmpty) return null;
    final sorted = [...rules]..sort(
      (a, b) => b.clave.trim().length.compareTo(a.clave.trim().length),
    );
    for (final rule in sorted) {
      final clave = rule.clave.trim().toUpperCase();
      if (clave.isNotEmpty && upper.contains(clave)) return rule;
    }
    return null;
  }
}
