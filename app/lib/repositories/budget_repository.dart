import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/domain_exception.dart';
import '../models/budget.dart';
import 'firestore_paths.dart';

class BudgetRepository {
  BudgetRepository({FirebaseFirestore? firestore})
    : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  final FirestorePaths _paths;

  Stream<List<Budget>> watch(String householdId) {
    return mapSnapshots(
      _paths.budgets(householdId).orderBy('nombre'),
      Budget.fromDoc,
    );
  }

  Future<Budget?> getById(String householdId, String budgetId) async {
    final snapshot = await _paths.budgets(householdId).doc(budgetId).get();
    if (!snapshot.exists) return null;
    return Budget.fromDoc(snapshot);
  }

  Future<Budget> create(String householdId, Budget draft) async {
    final ref = _paths.budgets(householdId).doc();
    final budget = draft.withId(ref.id);
    await ref.set(budget.toFirestore(isCreate: true));
    return budget;
  }

  Future<void> update(String householdId, Budget budget) {
    return _paths
        .budgets(householdId)
        .doc(budget.id)
        .update(budget.toFirestore(isCreate: false));
  }

  /// Deja un solo presupuesto activo. El resto pasa a `activo: false` en un batch.
  Future<void> setActive(String householdId, String budgetId) async {
    return setActivo(householdId, budgetId, true);
  }

  Future<void> setActivo(
    String householdId,
    String budgetId,
    bool activo,
  ) async {
    final collection = _paths.budgets(householdId);
    final target = await collection.doc(budgetId).get();
    if (!target.exists) {
      throw DomainException('No encontramos ese presupuesto.');
    }
    if (activo) {
      final active = await collection.where('activo', isEqualTo: true).get();
      final batch = _paths.firestore.batch();
      for (final doc in active.docs) {
        if (doc.id == budgetId) continue;
        batch.update(doc.reference, {
          'activo': false,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      batch.update(target.reference, {
        'activo': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } else {
      await target.reference.update({
        'activo': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> delete(String householdId, String budgetId) {
    return _paths.budgets(householdId).doc(budgetId).delete();
  }
}
