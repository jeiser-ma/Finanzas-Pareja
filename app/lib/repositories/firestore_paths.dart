import 'package:cloud_firestore/cloud_firestore.dart';

class FirestorePaths {
  FirestorePaths(this.firestore);

  final FirebaseFirestore firestore;

  CollectionReference<Map<String, dynamic>> get users => firestore.collection('users');

  DocumentReference<Map<String, dynamic>> user(String uid) => users.doc(uid);

  CollectionReference<Map<String, dynamic>> get households =>
      firestore.collection('households');

  DocumentReference<Map<String, dynamic>> household(String householdId) =>
      households.doc(householdId);

  CollectionReference<Map<String, dynamic>> accounts(String householdId) =>
      household(householdId).collection('accounts');

  CollectionReference<Map<String, dynamic>> budgets(String householdId) =>
      household(householdId).collection('budgets');

  CollectionReference<Map<String, dynamic>> movements(String householdId) =>
      household(householdId).collection('movements');

  CollectionReference<Map<String, dynamic>> conceptRules(String householdId) =>
      household(householdId).collection('concept_rules');

  CollectionReference<Map<String, dynamic>> mailRules(String householdId) =>
      household(householdId).collection('mail_rules');

  DocumentReference<Map<String, dynamic>> config(String householdId) =>
      household(householdId).collection('config').doc('general');
}

Stream<List<T>> mapSnapshots<T>(
  Query<Map<String, dynamic>> query,
  T Function(DocumentSnapshot<Map<String, dynamic>> doc) decode,
) {
  return query.snapshots().map(
    (snapshot) => snapshot.docs.map(decode).toList(growable: false),
  );
}
