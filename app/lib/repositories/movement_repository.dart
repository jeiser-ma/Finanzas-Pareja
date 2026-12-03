import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/ids.dart';
import '../models/domain_enums.dart';
import '../models/movement.dart';
import 'firestore_paths.dart';

class MovementRepository {
  MovementRepository({FirebaseFirestore? firestore})
    : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  final FirestorePaths _paths;

  CollectionReference<Map<String, dynamic>> _collection(String householdId) {
    return _paths.movements(householdId);
  }

  Stream<List<Movement>> watchAll(String householdId) {
    return mapSnapshots(
      _collection(householdId).orderBy('fecha', descending: true),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchRecent(String householdId, {int limit = 100}) {
    return mapSnapshots(
      _collection(householdId).orderBy('fecha', descending: true).limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByTipo(
    String householdId,
    MovementType tipo, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('tipo', isEqualTo: tipo.firestoreValue)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByCuenta(
    String householdId,
    String cuentaId, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('cuentaId', isEqualTo: cuentaId)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByCuentaAndTipo(
    String householdId, {
    required String cuentaId,
    required MovementType tipo,
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('cuentaId', isEqualTo: cuentaId)
          .where('tipo', isEqualTo: tipo.firestoreValue)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchPagosTarjeta(
    String householdId,
    String cuentaDestinoId, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('cuentaDestinoId', isEqualTo: cuentaDestinoId)
          .where('tipo', isEqualTo: MovementType.pagoTarjeta.firestoreValue)
          .orderBy('fechaCierre', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByPresupuesto(
    String householdId,
    String presupuestoId, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('presupuestoId', isEqualTo: presupuestoId)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByCategoria(
    String householdId,
    String categoria, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('categoria', isEqualTo: categoria)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchByUsuario(
    String householdId,
    String uid, {
    int limit = 100,
  }) {
    return mapSnapshots(
      _collection(householdId)
          .where('usuarioUids', arrayContains: uid)
          .orderBy('fecha', descending: true)
          .limit(limit),
      Movement.fromDoc,
    );
  }

  Stream<List<Movement>> watchInstallments(String householdId, String grupoCuotasId) {
    return mapSnapshots(
      _collection(householdId)
          .where('grupoCuotasId', isEqualTo: grupoCuotasId)
          .orderBy('cuotaActual'),
      Movement.fromDoc,
    );
  }

  Future<Movement?> getById(String householdId, String movementId) async {
    final snapshot = await _collection(householdId).doc(movementId).get();
    if (!snapshot.exists) return null;
    return Movement.fromDoc(snapshot);
  }

  /// Si [draft.id] viene vacío, genera un UUID v4. Para Gmail pasá `gmail_{msgId}`.
  Future<Movement> create(String householdId, Movement draft) async {
    final id = draft.id.trim().isEmpty ? newUuidV4() : draft.id.trim();
    final movement = draft.withId(id);
    await _collection(householdId)
        .doc(id)
        .set(movement.toFirestore(isCreate: true));
    return movement;
  }

  Future<void> update(String householdId, Movement movement) {
    return _collection(householdId)
        .doc(movement.id)
        .update(movement.toFirestore(isCreate: false));
  }

  Future<void> delete(String householdId, String movementId) {
    return _collection(householdId).doc(movementId).delete();
  }
}
