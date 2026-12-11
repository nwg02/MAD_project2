import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:project2/models/reminder_settings.dart';

class ReminderRepository {
  ReminderRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _documentFor(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('settings')
        .doc('reminderPreferences');
  }

  Future<ReminderSettings> load(String uid) async {
    final snapshot = await _documentFor(uid).get();
    return ReminderSettings.fromFirestore(snapshot.data());
  }

  Future<void> save(String uid, ReminderSettings settings) async {
    await _documentFor(uid).set(<String, dynamic>{
      ...settings.toFirestore(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
