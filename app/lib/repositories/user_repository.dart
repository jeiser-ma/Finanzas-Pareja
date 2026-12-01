import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/colors.dart';
import '../core/domain_exception.dart';
import '../models/app_user.dart';
import 'firestore_paths.dart';

class UserRepository {
  UserRepository({FirebaseFirestore? firestore})
    : paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  final FirestorePaths paths;

  Stream<AppUser?> watch(String uid) {
    return paths.user(uid).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return AppUser.fromDoc(snapshot);
    });
  }

  Future<AppUser?> getById(String uid) async {
    final snapshot = await paths.user(uid).get();
    if (!snapshot.exists) return null;
    return AppUser.fromDoc(snapshot);
  }

  /// Crea `users/{uid}` la primera vez y, si ya existe, refresca correo y avatar
  /// sin pisar el nombre, el color ni el hogar por defecto.
  Future<AppUser> syncSignedInUser(User user) async {
    final email = user.email?.trim() ?? '';
    if (email.isEmpty) {
      throw DomainException(
        'La cuenta de Google no tiene correo y no se puede crear el perfil.',
      );
    }
    final ref = paths.user(user.uid);
    final snapshot = await ref.get();
    if (!snapshot.exists) {
      final profile = AppUser(
        uid: user.uid,
        email: email,
        nombre: _nombreFrom(user, email),
        avatar: user.photoURL,
        color: colorForUid(user.uid),
      );
      await ref.set(profile.toCreateFirestore());
    } else {
      await ref.update({
        'email': email,
        'avatar': user.photoURL,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    final fresh = await ref.get();
    return AppUser.fromDoc(fresh);
  }

  Future<void> setDefaultHousehold(String uid, String householdId) {
    return paths.user(uid).update({
      'defaultHouseholdId': householdId,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  String _nombreFrom(User user, String email) {
    final display = user.displayName?.trim();
    final base = (display == null || display.isEmpty) ? email.split('@').first : display;
    if (base.length <= 80) return base;
    return base.substring(0, 80);
  }
}
