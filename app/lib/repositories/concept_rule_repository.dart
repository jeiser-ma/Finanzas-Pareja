import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/concept_rule.dart';
import 'firestore_paths.dart';

class ConceptRuleRepository {
  ConceptRuleRepository({FirebaseFirestore? firestore})
    : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  final FirestorePaths _paths;

  /// Entrega las reglas con la clave más larga primero.
  Stream<List<ConceptRule>> watch(String householdId) {
    return _paths.conceptRules(householdId).snapshots().map((snapshot) {
      final rules = snapshot.docs.map(ConceptRule.fromDoc).toList();
      rules.sort((a, b) => b.clave.length.compareTo(a.clave.length));
      return rules;
    });
  }

  Future<ConceptRule?> findByClave(String householdId, String clave) async {
    final snapshot = await _paths
        .conceptRules(householdId)
        .where('clave', isEqualTo: clave.trim().toUpperCase())
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return null;
    return ConceptRule.fromDoc(snapshot.docs.first);
  }

  Future<ConceptRule> create(String householdId, ConceptRule draft) async {
    final ref = _paths.conceptRules(householdId).doc();
    final rule = draft.withId(ref.id);
    await ref.set(rule.toFirestore(isCreate: true));
    return rule;
  }

  Future<void> update(String householdId, ConceptRule rule) {
    return _paths
        .conceptRules(householdId)
        .doc(rule.id)
        .update(rule.toFirestore(isCreate: false));
  }

  Future<void> delete(String householdId, String ruleId) {
    return _paths.conceptRules(householdId).doc(ruleId).delete();
  }
}
