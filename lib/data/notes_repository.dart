part of 'app_repository.dart';

extension NotesRepository on AppRepository {
  CollectionReference<Map<String, dynamic>> _notes(String ownerUid) {
    if (currentUser?.uid != ownerUid) {
      throw StateError('تغيرت الجلسة؛ أعد فتح الملاحظات');
    }
    return users.doc(ownerUid).collection('notes');
  }

  Stream<List<PersonalNote>> watchNotes(String ownerUid) =>
      _notes(ownerUid).snapshots(includeMetadataChanges: true).map((snapshot) =>
          filterPersonalNotes(snapshot.docs.map(PersonalNote.fromDoc), ''));

  String newNoteId(String ownerUid) => _notes(ownerUid).doc().id;

  Future<bool> saveNote(
      {required String ownerUid,
      required String id,
      required String title,
      required String body,
      required bool pinned,
      required bool isNew,
      void Function(Object)? onSyncError}) async {
    if (title.trim().isEmpty ||
        title.trim().length > 120 ||
        body.trim().length > 10000) {
      throw const FormatException(
          'أدخل عنوانًا حتى 120 حرفًا ونصًا حتى 10000 حرف');
    }
    final ref = _notes(ownerUid).doc(id);
    final data = <String, dynamic>{
      'title': title.trim(),
      'body': body.trim(),
      'pinned': pinned,
      'updatedAt': FieldValue.serverTimestamp()
    };
    late final Future<void> write;
    if (isNew) {
      write = ref.set({
        ...data,
        'createdByUid': ownerUid,
        'createdAt': FieldValue.serverTimestamp()
      });
    } else {
      write = ref.update(data);
    }
    return _noteWrite(write, onSyncError: onSyncError);
  }

  Future<bool> _noteWrite(Future<void> write,
      {void Function(Object)? onSyncError}) async {
    try {
      await write.timeout(const Duration(seconds: 3));
      return true;
    } on TimeoutException {
      unawaited(write.catchError((Object error) {
        onSyncError?.call(error);
      }));
      return false;
    }
  }

  Future<bool> pinNote(String ownerUid, PersonalNote note,
          {void Function(Object)? onSyncError}) =>
      _noteWrite(
          _notes(ownerUid).doc(note.id).update({
            'pinned': !note.pinned,
            'updatedAt': FieldValue.serverTimestamp()
          }),
          onSyncError: onSyncError);
  Future<bool> deleteNote(String ownerUid, String id,
          {void Function(Object)? onSyncError}) =>
      _noteWrite(_notes(ownerUid).doc(id).delete(), onSyncError: onSyncError);
}
