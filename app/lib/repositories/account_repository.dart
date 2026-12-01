import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/account.dart';
import 'firestore_paths.dart';

class AccountRepository {
  AccountRepository({FirebaseFirestore? firestore})
    : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  final FirestorePaths _paths;

  Stream<List<Account>> watch(String householdId) {
    return mapSnapshots(
      _paths.accounts(householdId).orderBy('nombre'),
      Account.fromDoc,
    );
  }

  Future<Account?> getById(String householdId, String accountId) async {
    final snapshot = await _paths.accounts(householdId).doc(accountId).get();
    if (!snapshot.exists) return null;
    return Account.fromDoc(snapshot);
  }

  Future<Account> create(String householdId, Account draft) async {
    final ref = _paths.accounts(householdId).doc();
    final account = draft.withId(ref.id);
    await ref.set(account.toFirestore(isCreate: true));
    return account;
  }

  Future<void> update(String householdId, Account account) {
    return _paths
        .accounts(householdId)
        .doc(account.id)
        .update(account.toFirestore(isCreate: false));
  }

  Future<void> setActiva(String householdId, String accountId, {required bool activa}) {
    return _paths.accounts(householdId).doc(accountId).update({
      'activa': activa,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> delete(String householdId, String accountId) {
    return _paths.accounts(householdId).doc(accountId).delete();
  }
}
