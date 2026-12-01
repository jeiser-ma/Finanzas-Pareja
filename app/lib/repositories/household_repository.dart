import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/domain_exception.dart';
import '../core/firestore_codec.dart';
import '../models/app_user.dart';
import '../models/domain_enums.dart';
import '../models/household.dart';
import 'firestore_paths.dart';
import 'household_config_repository.dart';
import 'user_repository.dart';

class HouseholdRepository {
  HouseholdRepository({
    FirebaseFirestore? firestore,
    UserRepository? users,
    HouseholdConfigRepository? configs,
  }) : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance),
       _users = users ?? UserRepository(firestore: firestore),
       _configs = configs ?? HouseholdConfigRepository(firestore: firestore);

  final FirestorePaths _paths;
  final UserRepository _users;
  final HouseholdConfigRepository _configs;

  Stream<List<Household>> watchForUser(String uid) {
    return _paths.households
        .where('memberUids', arrayContains: uid)
        .snapshots()
        .map((snapshot) {
          final households = snapshot.docs.map(Household.fromDoc).toList();
          households.sort(
            (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
          );
          return households;
        });
  }

  Future<Household?> getById(String householdId) async {
    final snapshot = await _paths.household(householdId).get();
    if (!snapshot.exists) return null;
    return Household.fromDoc(snapshot);
  }

  /// Crea el hogar, después `config/general` y deja ese hogar como predeterminado.
  ///
  /// No van en un mismo batch: las reglas de `config` comprueban la membresía
  /// con `get()`, que no ve escrituras todavía no confirmadas.
  Future<Household> create({
    required AppUser owner,
    required String nombre,
    String monedaDefault = 'UYU',
  }) async {
    final moneda = monedaDefault.trim().toUpperCase();
    final ref = _paths.households.doc();
    final member = HouseholdMember(
      uid: owner.uid,
      nombre: owner.nombre,
      email: owner.email,
      avatar: owner.avatar,
      color: owner.color,
      role: HouseholdRole.owner,
    );
    final household = Household(
      id: ref.id,
      nombre: nombre,
      ownerUid: owner.uid,
      memberUids: [owner.uid],
      members: {owner.uid: member},
      monedaDefault: moneda,
    );
    await ref.set(household.toCreateFirestore());
    await _configs.ensureInitial(ref.id);
    await _users.setDefaultHousehold(owner.uid, ref.id);
    return household;
  }

  Future<void> updateMetadata({
    required String householdId,
    required String nombre,
    required String monedaDefault,
  }) {
    final trimmed = nombre.trim();
    requireText(trimmed, 'El nombre del hogar', max: 80);
    final moneda = monedaDefault.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(moneda)) {
      throw DomainException(
        'La moneda debe ser un código de 3 letras, por ejemplo UYU.',
      );
    }
    return _paths.household(householdId).update({
      'nombre': trimmed,
      'monedaDefault': moneda,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Borra solo el documento del hogar. Las subcolecciones quedan en Firestore.
  Future<void> delete(String householdId) {
    return _paths.household(householdId).delete();
  }
}
