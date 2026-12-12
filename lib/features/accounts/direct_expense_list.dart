import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/models/domain_models.dart';

/// A separate destination per author and kind preserves regular/private visibility.
class DirectExpenseList {
  DirectExpenseList(this.authorUid, this.kind);
  final String authorUid;
  final ListKind kind;
  String get id => 'direct_${kind.name}_$authorUid';
  ExpenseListRecord get draft => ExpenseListRecord(
      id: id,
      name: kind == ListKind.private ? 'مصروفات خاصة مباشرة' : 'مصروفات مباشرة',
      kind: kind,
      createdByUid: authorUid,
      total: 0,
      createdAt: DateTime.now());

  Future<void> ensure(DocumentReference<Map<String, dynamic>> account) async {
    final ref = account.collection('lists').doc(id);
    final data = <String, dynamic>{
      'createdByUid': authorUid,
      'kind': kind.name,
      'name': draft.name,
      'createdAt': FieldValue.serverTimestamp(),
      'lastActivityAt': FieldValue.serverTimestamp(),
      'total': FieldValue.increment(0),
      'participantClientIds': <String>[],
      'participantEmails': <String>[],
      'sortOrder': DateTime.now().microsecondsSinceEpoch,
    };
    try {
      await ref.firestore.runTransaction((tx) async {
        if (!(await tx.get(ref)).exists) tx.set(ref, data);
      });
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') rethrow;
      // Members may create their own list but cannot read a missing document.
      // The immutable creation timestamp prevents replacement on a racing create.
      try {
        await ref.set(data, SetOptions(merge: true));
      } on FirebaseException catch (race) {
        if (race.code != 'permission-denied') rethrow;
        final existing = (await ref.get()).data();
        if (existing?['createdByUid'] != authorUid ||
            existing?['kind'] != kind.name) {
          rethrow;
        }
      }
    }
  }
}
