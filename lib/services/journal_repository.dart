import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:project2/models/journal_entry.dart';

class JournalRepository {
  JournalRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _entriesFor(String uid) {
    return _firestore.collection('users').doc(uid).collection('entries');
  }

  Stream<List<JournalEntry>> watchEntries(String uid) {
    return _entriesFor(uid)
        .orderBy('entryDate', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(JournalEntry.fromFirestore)
              .toList(growable: false),
        );
  }

  Future<void> saveEntry(String uid, JournalEntry entry) async {
    final document = _entriesFor(uid).doc(entry.id);
    final existing = await document.get();
    if (existing.exists) {
      await document.update(entry.toFirestore(isNew: false));
    } else {
      await document.set(entry.toFirestore(isNew: true));
    }
  }

  Future<void> deleteEntry(String uid, String entryId) async {
    await _entriesFor(uid).doc(entryId).delete();
  }
}
