part of 'app_repository.dart';

extension SharedSavingsRepository on AppRepository {
  CollectionReference<Map<String, dynamic>> get savingsJars =>
      _db.collection('shared_savings');
  String newSavingsJarId() => savingsJars.doc().id;
  String newSavingsContributionId(String jarId) =>
      savingsJars.doc(jarId).collection('contributions').doc().id;
  Stream<SharedSavings?> watchSavingsJar(String id) =>
      savingsJars.doc(id).snapshots().map((snapshot) =>
          snapshot.exists ? savingsJarFromFields(id, snapshot.data()!) : null);

  Stream<List<SharedSavings>> watchOwnedSavings(String owner) => savingsJars
      .where('ownerUid', isEqualTo: owner)
      .snapshots()
      .map((s) => s.docs.map((d) => savingsJarFromFields(d.id, d.data())).toList());
  Stream<List<SharedSavings>> watchJoinedSavings(String email) => savingsJars
      .where('memberEmails', arrayContains: savingsEmail(email))
      .snapshots()
      .map((s) => s.docs.map((d) => savingsJarFromFields(d.id, d.data())).toList());
  Stream<List<SavingsContribution>> watchSavingsContributions(String id) =>
      savingsJars.doc(id).collection('contributions').snapshots().map((s) =>
          s.docs.map((d) => savingsContributionFromFields(d.id, d.data())).toList()
            ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt)));
  void _savingsSession(String actor) {
    if (currentUser?.uid != actor) {
      throw StateError('تغيرت الجلسة؛ أعد فتح الحصالة');
    }
  }

  Future<void> saveSavingsJarDraft(
          String actor, String id, SavingsJarDraft draft,
          {required bool isNew}) =>
      saveSavingsJar(actor, id, SavingsJarMapper.toFields(draft), isNew: isNew);

  Future<void> saveSavingsJar(
      String actor, String id, Map<String, dynamic> fields,
      {required bool isNew}) async {
    _savingsSession(actor);
    final ref = savingsJars.doc(id);
    await _runFinancialTransaction('saveSavingsJar', (tx) async {
      final snapshot = await tx.get(ref);
      if (isNew && snapshot.exists) return;
      if (!isNew && !snapshot.exists) throw StateError('الحصالة غير موجودة');
      if (snapshot.exists && snapshot.data()!['ownerUid'] != actor) {
        throw StateError('إدارة الحصالة للمالك فقط');
      }
      final data = <String, dynamic>{
        'ownerUid': actor,
        'ownerName': currentUser?.displayName ?? 'صاحب الحصالة',
        'ownerEmail': savingsEmail(currentUser?.email ?? ''),
        'memberEmails': <String>[],
        'virtualMembers': <String, String>{},
        'archived': false,
        'createdAt': FieldValue.serverTimestamp(),
        ...?snapshot.data(),
        ...fields,
        'updatedAt': FieldValue.serverTimestamp()
      };
      validateSharedSavings(data);
      tx.set(ref, data);
    });
  }

  Future<void> changeSavingsMembers(String actor, String id,
      {String? email, String? virtualName, bool remove = false}) async {
    _savingsSession(actor);
    final ref = savingsJars.doc(id);
    final virtualId = ref.collection('contributions').doc().id;
    await _runFinancialTransaction('changeSavingsMembers', (tx) async {
      final snapshot = await tx.get(ref);
      if (!snapshot.exists) throw StateError('الحصالة غير موجودة');
      final jar = savingsJarFromFields(id, snapshot.data()!);
      if (jar.ownerUid != actor) throw StateError('إدارة الأعضاء للمالك فقط');
      final emails = [...jar.emails];
      final virtuals = {...jar.virtualMembers};
      if (email != null) {
        final normalized = savingsEmail(email);
        if (remove) {
          emails.remove(normalized);
        } else {
          if (emails.contains(normalized)) {
            throw StateError('المشارك مضاف بالفعل');
          }
          emails.add(normalized);
        }
      }
      if (virtualName != null) virtuals[virtualId] = virtualName.trim();
      final update = {'memberEmails': emails, 'virtualMembers': virtuals};
      validateSharedSavings({...snapshot.data()!, ...update});
      tx.update(ref, {...update, 'updatedAt': FieldValue.serverTimestamp()});
    });
  }

  Future<void> addSavingsContribution(
      String actor, String jarId, String entryId,
      {required String participantKey,
      required int amountMinor,
      required DateTime date,
      required String note}) async {
    _savingsSession(actor);
    if (amountMinor <= 0 ||
        amountMinor > 100000000000000 ||
        note.length > 500) {
      throw const FormatException('تحقق من مبلغ المساهمة وملاحظتها');
    }
    if (date.isAfter(DateTime.now())) {
      throw const FormatException('لا يمكن تسجيل مساهمة بتاريخ مستقبلي');
    }
    final ref = savingsJars.doc(jarId);
    final entry = ref.collection('contributions').doc(entryId);
    final wallet = users.doc(actor).collection('wallets').doc('personal');
    final walletEntry =
        wallet.collection('transactions').doc('savings_${jarId}_$entryId');
    await _runWalletMovement('addSavingsContribution', (tx) async {
      final jarDoc = await tx.get(ref);
      final existing = await tx.get(entry);
      if (!jarDoc.exists) throw StateError('الحصالة غير موجودة');
      if (existing.exists) {
        final d = existing.data()!;
        if (d['amountMinor'] != amountMinor ||
            d['participantKey'] != participantKey ||
            d['date'] != Timestamp.fromDate(date) ||
            d['note'] != note.trim()) {
          throw SavingsContributionConflict(
              'سُجلت العملية سابقًا؛ أعد فتح السجل');
        }
        return;
      }
      final walletDoc = await tx.get(wallet);
      final walletData = walletDoc.data();
      if (walletData == null || (walletData['dataVersion'] as num? ?? 0) < 2) {
        throw StateError('افتح المحفظة وهي متصلة بالإنترنت قبل تمويل الحصالة');
      }
      final available = numberFrom(walletData['balance']);
      final debit = amountMinor / 100;
      if (!available.isFinite || available < debit) {
        throw InsufficientSavingsFunds('رصيد محفظتك غير كافٍ لهذه المساهمة');
      }
      final jar = savingsJarFromFields(jarId, jarDoc.data()!);
      if (jar.archived) throw StateError('الحصالة مؤرشفة');
      final participantName = jar.participants[participantKey];
      if (participantName == null) throw StateError('المشارك لم يعد موجودًا');
      final allowed = actor == jar.ownerUid
          ? participantKey == 'owner:$actor' ||
              participantKey.startsWith('virtual:')
          : participantKey == 'email:${savingsEmail(currentUser?.email ?? '')}';
      if (!allowed) {
        throw StateError('يمكنك تسجيل مساهمتك الشخصية فقط');
      }
      tx.update(wallet, {
        'balance': _BalanceDelta(-debit),
        'lastSavingsJarId': jarId,
        'lastSavingsEntryId': entryId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(walletEntry, {
        'title': 'تحويل إلى حصالة ${jar.title}',
        'type': 'transfer_to_savings',
        'amount': debit,
        'source': jar.title,
        'savingsJarId': jarId,
        'savingsContributionId': entryId,
        'date': Timestamp.fromDate(date),
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(entry, {
        'fundingOwnerUid': actor,
        'walletTransactionId': walletEntry.id,
        'actorUid': actor,
        'actorName': currentUser?.displayName ?? 'مستخدم',
        'participantKey': participantKey,
        'participantName': participantName,
        'amountMinor': amountMinor,
        'date': Timestamp.fromDate(date),
        'note': note.trim(),
        'createdAt': FieldValue.serverTimestamp()
      });
    });
  }
}
