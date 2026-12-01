import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/domain_exception.dart';
import '../core/firestore_codec.dart';
import 'domain_enums.dart';

/// Regla de correo en `households/{householdId}/mail_rules/{ruleId}`.
class MailRule {
  const MailRule({
    required this.id,
    required this.nombre,
    required this.ownerUid,
    required this.regexGmail,
    required this.tipoMov,
    this.fromGmail = '',
    this.subjectGmail = '',
    this.tagGmail = '',
    this.cuentaId,
    this.activo = true,
    this.excludeFrom = const [],
    this.excludeSubject = const [],
    this.excludeBody = const [],
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String nombre;
  final String ownerUid;
  final String fromGmail;
  final String subjectGmail;
  final String regexGmail;
  final String tagGmail;
  final MovementType tipoMov;
  final String? cuentaId;
  final bool activo;
  final List<String> excludeFrom;
  final List<String> excludeSubject;
  final List<String> excludeBody;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  MailRule withId(String id) {
    return MailRule(
      id: id,
      nombre: nombre,
      ownerUid: ownerUid,
      fromGmail: fromGmail,
      subjectGmail: subjectGmail,
      regexGmail: regexGmail,
      tagGmail: tagGmail,
      tipoMov: tipoMov,
      cuentaId: cuentaId,
      activo: activo,
      excludeFrom: excludeFrom,
      excludeSubject: excludeSubject,
      excludeBody: excludeBody,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory MailRule.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return MailRule.fromMap(doc.id, dataOf(doc));
  }

  factory MailRule.fromMap(String id, Map<String, dynamic> data) {
    return MailRule(
      id: id,
      nombre: readString(data['nombre'], 'nombre'),
      ownerUid: readString(data['ownerUid'], 'ownerUid'),
      fromGmail: readOptionalString(data['fromGmail'], 'fromGmail') ?? '',
      subjectGmail: readOptionalString(data['subjectGmail'], 'subjectGmail') ?? '',
      regexGmail: readString(data['regexGmail'], 'regexGmail'),
      tagGmail: readOptionalString(data['tagGmail'], 'tagGmail') ?? '',
      tipoMov: MovementType.parse(readString(data['tipoMov'], 'tipoMov')),
      cuentaId: blankToNull(readOptionalString(data['cuentaId'], 'cuentaId')),
      activo: data['activo'] == true,
      excludeFrom: _stringListOrEmpty(data['excludeFrom'], 'excludeFrom'),
      excludeSubject: _stringListOrEmpty(data['excludeSubject'], 'excludeSubject'),
      excludeBody: _stringListOrEmpty(data['excludeBody'], 'excludeBody'),
      createdAt: readDate(data['createdAt']),
      updatedAt: readDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore({required bool isCreate}) {
    final trimmedName = nombre.trim();
    requireText(trimmedName, 'El nombre de la regla', max: 80);
    requireText(ownerUid, 'El dueño de la regla', max: 128);
    final regex = regexGmail.trim();
    requireText(regex, 'La expresión', max: 500);
    final from = fromGmail.trim();
    final subject = subjectGmail.trim();
    if (from.length > 200 || subject.length > 200) {
      throw DomainException('El remitente y el asunto admiten hasta 200 caracteres.');
    }
    if (from.isEmpty && subject.isEmpty) {
      throw DomainException('La regla necesita un remitente o un asunto.');
    }
    final tag = tagGmail.trim();
    if (tag.length > 80) {
      throw DomainException('La etiqueta admite hasta 80 caracteres.');
    }
    final accountId = blankToNull(cuentaId);
    if (accountId != null && accountId.length > 80) {
      throw DomainException('La cuenta admite hasta 80 caracteres.');
    }
    return {
      'nombre': trimmedName,
      'ownerUid': ownerUid.trim(),
      'fromGmail': from,
      'subjectGmail': subject,
      'regexGmail': regex,
      'tagGmail': tag,
      'tipoMov': tipoMov.firestoreValue,
      'cuentaId': accountId,
      'activo': activo,
      'excludeFrom': _cleanList(excludeFrom),
      'excludeSubject': _cleanList(excludeSubject),
      'excludeBody': _cleanList(excludeBody),
      if (isCreate) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static List<String> _stringListOrEmpty(dynamic value, String field) {
    if (value == null) return const [];
    return readStringList(value, field);
  }

  static List<String> _cleanList(List<String> values) {
    return [
      for (final value in values)
        if (value.trim().isNotEmpty) value.trim(),
    ];
  }
}
