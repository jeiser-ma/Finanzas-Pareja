import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/mail_rule.dart';
import 'firestore_paths.dart';

class MailRuleRepository {
  MailRuleRepository({FirebaseFirestore? firestore})
    : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  final FirestorePaths _paths;

  Stream<List<MailRule>> watch(String householdId) {
    return mapSnapshots(
      _paths.mailRules(householdId).orderBy('nombre'),
      MailRule.fromDoc,
    );
  }

  Stream<List<MailRule>> watchActiveForOwner(String householdId, String ownerUid) {
    return mapSnapshots(
      _paths
          .mailRules(householdId)
          .where('activo', isEqualTo: true)
          .where('ownerUid', isEqualTo: ownerUid),
      MailRule.fromDoc,
    );
  }

  Future<MailRule?> getById(String householdId, String ruleId) async {
    final snapshot = await _paths.mailRules(householdId).doc(ruleId).get();
    if (!snapshot.exists) return null;
    return MailRule.fromDoc(snapshot);
  }

  Future<MailRule> create(String householdId, MailRule draft) async {
    final ref = _paths.mailRules(householdId).doc();
    final rule = draft.withId(ref.id);
    await ref.set(rule.toFirestore(isCreate: true));
    return rule;
  }

  Future<void> update(String householdId, MailRule rule) {
    return _paths
        .mailRules(householdId)
        .doc(rule.id)
        .update(rule.toFirestore(isCreate: false));
  }

  Future<void> delete(String householdId, String ruleId) {
    return _paths.mailRules(householdId).doc(ruleId).delete();
  }
}
