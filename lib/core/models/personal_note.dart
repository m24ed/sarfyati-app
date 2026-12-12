import 'package:cloud_firestore/cloud_firestore.dart';

class PersonalNote {
  const PersonalNote(
      {required this.id,
      required this.title,
      required this.body,
      required this.pinned,
      required this.updatedAt,
      this.pending = false});
  final String id, title, body;
  final bool pinned, pending;
  final DateTime updatedAt;
  factory PersonalNote.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return PersonalNote(
        id: doc.id,
        title: data['title'] as String,
        body: data['body'] as String,
        pinned: data['pinned'] as bool,
        updatedAt:
            (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        pending: doc.metadata.hasPendingWrites);
  }
}

List<PersonalNote> filterPersonalNotes(
    Iterable<PersonalNote> notes, String query) {
  final text = query.trim().toLowerCase();
  return notes
      .where((n) => '${n.title}\n${n.body}'.toLowerCase().contains(text))
      .toList()
    ..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      final date = b.updatedAt.compareTo(a.updatedAt);
      return date == 0 ? a.id.compareTo(b.id) : date;
    });
}
