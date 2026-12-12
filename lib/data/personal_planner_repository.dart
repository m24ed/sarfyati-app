part of 'app_repository.dart';

extension PersonalPlannerRepository on AppRepository {
  CollectionReference<Map<String, dynamic>> plannerRef(String owner) {
    if (currentUser?.uid != owner) {
      throw StateError('تغيرت الجلسة؛ أعد فتح الصفحة');
    }
    return users.doc(owner).collection('planner');
  }

  Stream<List<PlannerItem>> watchPlanner(String owner) => plannerRef(owner)
      .snapshots()
      .map((s) => s.docs.map((d) => PlannerItem(d.id, d.data())).toList()
        ..sort((a, b) {
          if (a.completed != b.completed) return a.completed ? 1 : -1;
          return (b.date('createdAt') ?? DateTime(2000))
              .compareTo(a.date('createdAt') ?? DateTime(2000));
        }));
  Future<void> savePlanner(String owner, String id, Map<String, dynamic> fields,
      {required bool isNew}) async {
    final ref = plannerRef(owner).doc(id);
    await _db.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      if (!isNew && !snapshot.exists) throw StateError('تم حذف العنصر');
      if (isNew && snapshot.exists) return;
      final old = snapshot.data();
      final data = <String, dynamic>{
        'progress': 0.0,
        'done': false,
        'days': <String>[],
        'entries': <Map<String, dynamic>>[],
        'ownerUid': owner,
        'createdAt': Timestamp.now(),
        ...?old,
        ...fields,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (old != null && old['kind'] != fields['kind']) {
        throw StateError('لا يمكن تغيير نوع العنصر');
      }
      if (old != null &&
          (old['days'] as List).isNotEmpty &&
          (old['startsAt'] != fields['startsAt'] ||
              old['endsAt'] != fields['endsAt'])) {
        throw StateError('لا يمكن تغيير مدة تحدٍ بعد تسجيل أيامه');
      }
      if (old != null &&
          (old['entries'] as List).isNotEmpty &&
          (old['goalType'] != fields['goalType'] || fields['target'] == 0)) {
        throw StateError('احتفظ بنوع الهدف ومبلغه بعد تسجيل التقدم');
      }
      validatePlanner(data);
      tx.set(ref, data);
    });
  }

  Future<void> updatePlannerProgress(String owner, String id,
      Map<String, dynamic> Function(PlannerItem) update) async {
    final ref = plannerRef(owner).doc(id);
    await _db.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      if (!snapshot.exists) throw StateError('تم حذف العنصر');
      final changes = update(PlannerItem(id, snapshot.data()!));
      if (changes.isNotEmpty) {
        tx.update(ref, {...changes, 'updatedAt': FieldValue.serverTimestamp()});
      }
    });
  }

  Future<void> deletePlanner(String owner, String id) =>
      plannerRef(owner).doc(id).delete();
}
