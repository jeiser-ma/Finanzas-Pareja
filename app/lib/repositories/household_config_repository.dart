import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/firestore_codec.dart';
import '../models/household_config.dart';
import 'firestore_paths.dart';

class HouseholdConfigRepository {
  HouseholdConfigRepository({FirebaseFirestore? firestore})
    : paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  final FirestorePaths paths;

  Stream<HouseholdConfig?> watch(String householdId) {
    return paths.config(householdId).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return HouseholdConfig.fromDoc(snapshot);
    });
  }

  Future<HouseholdConfig?> get(String householdId) async {
    final snapshot = await paths.config(householdId).get();
    if (!snapshot.exists) return null;
    return HouseholdConfig.fromDoc(snapshot);
  }

  /// Crea `config/general` si el hogar todavía no lo tiene.
  Future<void> ensureInitial(String householdId) async {
    final ref = paths.config(householdId);
    final snapshot = await ref.get();
    if (snapshot.exists) return;
    await ref.set(HouseholdConfig.initial().toFirestore());
  }

  Future<void> addCategoria(String householdId, String categoria) {
    return _addItem(householdId, 'categorias', categoria, 'La categoría');
  }

  Future<void> removeCategoria(String householdId, String categoria) {
    return _removeItem(householdId, 'categorias', categoria);
  }

  Future<void> addSubcategoria(String householdId, String subcategoria) {
    return _addItem(householdId, 'subcategorias', subcategoria, 'La subcategoría');
  }

  Future<void> removeSubcategoria(String householdId, String subcategoria) {
    return _removeItem(householdId, 'subcategorias', subcategoria);
  }

  Future<void> _addItem(
    String householdId,
    String field,
    String value,
    String label,
  ) {
    final trimmed = value.trim();
    requireText(trimmed, label, max: 80);
    return paths.config(householdId).update({
      field: FieldValue.arrayUnion([trimmed]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _removeItem(String householdId, String field, String value) {
    final trimmed = value.trim();
    requireText(trimmed, 'El valor', max: 80);
    return paths.config(householdId).update({
      field: FieldValue.arrayRemove([trimmed]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
