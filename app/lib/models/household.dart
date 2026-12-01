import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/domain_exception.dart';
import '../core/firestore_codec.dart';
import 'domain_enums.dart';

class HouseholdMember {
  const HouseholdMember({
    required this.uid,
    required this.nombre,
    required this.email,
    required this.color,
    required this.role,
    this.avatar,
    this.joinedAt,
  });

  final String uid;
  final String nombre;
  final String email;
  final String? avatar;
  final String color;
  final HouseholdRole role;
  final DateTime? joinedAt;

  factory HouseholdMember.fromMap(String uid, Map<String, dynamic> data) {
    return HouseholdMember(
      uid: uid,
      nombre: readString(data['nombre'], 'nombre').trim(),
      email: readString(data['email'], 'email').trim(),
      avatar: blankToNull(readOptionalString(data['avatar'], 'avatar')),
      color: blankToNull(readOptionalString(data['color'], 'color')) ?? '#2563EB',
      role: HouseholdRole.parse(readString(data['role'], 'role')),
      joinedAt: readDate(data['joinedAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    requireText(nombre, 'El nombre', max: 80);
    requireText(email, 'El correo', max: 120);
    return {
      'nombre': nombre.trim(),
      'email': email.trim(),
      'avatar': blankToNull(avatar),
      'color': color,
      'role': role.firestoreValue,
      'joinedAt': joinedAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(joinedAt!),
    };
  }
}

/// Espacio financiero compartido en `households/{householdId}`.
class Household {
  const Household({
    required this.id,
    required this.nombre,
    required this.ownerUid,
    required this.memberUids,
    required this.members,
    required this.monedaDefault,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String nombre;
  final String ownerUid;
  final List<String> memberUids;
  final Map<String, HouseholdMember> members;
  final String monedaDefault;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool isOwner(String uid) => ownerUid == uid;

  HouseholdMember? member(String uid) => members[uid];

  factory Household.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Household.fromMap(doc.id, dataOf(doc));
  }

  factory Household.fromMap(String id, Map<String, dynamic> data) {
    final rawMembers = readMap(data['members'], 'members');
    return Household(
      id: id,
      nombre: readString(data['nombre'], 'nombre').trim(),
      ownerUid: readString(data['ownerUid'], 'ownerUid'),
      memberUids: readStringList(data['memberUids'], 'memberUids'),
      members: {
        for (final entry in rawMembers.entries)
          entry.key: HouseholdMember.fromMap(
            entry.key,
            readMap(entry.value, 'members.${entry.key}'),
          ),
      },
      monedaDefault: readString(data['monedaDefault'], 'monedaDefault').trim(),
      createdAt: readDate(data['createdAt']),
      updatedAt: readDate(data['updatedAt']),
    );
  }

  /// Documento inicial. Las reglas exigen un solo miembro: quien lo crea.
  Map<String, dynamic> toCreateFirestore() {
    final trimmedName = nombre.trim();
    requireText(trimmedName, 'El nombre del hogar', max: 80);
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(monedaDefault)) {
      throw DomainException(
        'La moneda debe ser un código de 3 letras, por ejemplo UYU.',
      );
    }
    if (memberUids.length != 1 || !memberUids.contains(ownerUid)) {
      throw DomainException('Un hogar nuevo tiene un solo miembro: quien lo crea.');
    }
    final owner = members[ownerUid];
    if (owner == null) {
      throw DomainException('El hogar tiene que incluir a quien lo crea.');
    }
    return {
      'nombre': trimmedName,
      'ownerUid': ownerUid,
      'memberUids': memberUids,
      'members': {ownerUid: owner.toFirestore()},
      'monedaDefault': monedaDefault,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
