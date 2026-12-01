import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/domain_exception.dart';
import '../core/firestore_codec.dart';

/// Perfil global en `users/{uid}`.
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    required this.nombre,
    required this.color,
    this.avatar,
    this.defaultHouseholdId,
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final String email;
  final String nombre;
  final String? avatar;
  final String color;
  final String? defaultHouseholdId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return AppUser.fromMap(doc.id, dataOf(doc));
  }

  factory AppUser.fromMap(String id, Map<String, dynamic> data) {
    final uid = readString(data['uid'], 'uid');
    if (uid != id) {
      throw DomainException('El uid del perfil no coincide con el documento.');
    }
    final email = readString(data['email'], 'email').trim();
    final nombre = readString(data['nombre'], 'nombre').trim();
    requireText(email, 'El correo', max: 120);
    requireText(nombre, 'El nombre', max: 80);
    return AppUser(
      uid: uid,
      email: email,
      nombre: nombre,
      avatar: blankToNull(readOptionalString(data['avatar'], 'avatar')),
      color: blankToNull(readOptionalString(data['color'], 'color')) ?? '#2563EB',
      defaultHouseholdId: blankToNull(
        readOptionalString(data['defaultHouseholdId'], 'defaultHouseholdId'),
      ),
      createdAt: readDate(data['createdAt']),
      updatedAt: readDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toCreateFirestore() {
    requireText(email, 'El correo', max: 120);
    requireText(nombre, 'El nombre', max: 80);
    return {
      'uid': uid,
      'email': email.trim(),
      'nombre': nombre.trim(),
      'avatar': blankToNull(avatar),
      'color': color,
      'defaultHouseholdId': blankToNull(defaultHouseholdId),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
