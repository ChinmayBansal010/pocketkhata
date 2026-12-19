import 'package:firebase_database/firebase_database.dart';
import '../models/personal_note.dart';
import '../models/personal_reminder.dart';

class PersonalWorkspaceService {
  final DatabaseReference _notesRef;
  final DatabaseReference _remindersRef;

  PersonalWorkspaceService({required String uid})
    : _notesRef = FirebaseDatabase.instance
          .ref()
          .child(uid)
          .child('personalWorkspace')
          .child('notes'),
      _remindersRef = FirebaseDatabase.instance
          .ref()
          .child(uid)
          .child('personalWorkspace')
          .child('reminders');

  Stream<List<PersonalNote>> get notesStream => _notesRef.onValue.map((event) {
    final data = event.snapshot.value;
    if (data is! Map) return <PersonalNote>[];
    return data.entries
        .where((entry) => entry.value is Map)
        .map(
          (entry) =>
              PersonalNote.fromMap(entry.key.toString(), entry.value as Map),
        )
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  });

  Stream<List<PersonalReminder>> get remindersStream =>
      _remindersRef.onValue.map((event) {
        final data = event.snapshot.value;
        if (data is! Map) return <PersonalReminder>[];
        return data.entries
            .where((entry) => entry.value is Map)
            .map(
              (entry) => PersonalReminder.fromMap(
                entry.key.toString(),
                entry.value as Map,
              ),
            )
            .toList()
          ..sort((a, b) => a.eventDate.compareTo(b.eventDate));
      });

  Future<void> saveNote(PersonalNote note) async {
    final id = note.id.isEmpty ? _notesRef.push().key! : note.id;
    await _notesRef.child(id).set(note.toMap());
  }

  Future<void> deleteNote(String id) => _notesRef.child(id).remove();

  Future<String> createReminder(PersonalReminder reminder) async {
    final id = reminder.id.isEmpty ? _remindersRef.push().key! : reminder.id;
    await _remindersRef.child(id).set(reminder.toMap());
    return id;
  }

  Future<void> updateReminder(PersonalReminder reminder) =>
      _remindersRef.child(reminder.id).set(reminder.toMap());

  Future<void> setReminderCompleted(
    PersonalReminder reminder,
    bool completed,
  ) => _remindersRef.child(reminder.id).child('completed').set(completed);

  Future<void> deleteReminder(String id) => _remindersRef.child(id).remove();
}
