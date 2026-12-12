part of 'app_repository.dart';

extension FinancialCommitmentsRepository on AppRepository {
  CollectionReference<Map<String, dynamic>> get _debts =>
      users.doc(uid).collection('debts');

  CollectionReference<Map<String, dynamic>> get _installments =>
      users.doc(uid).collection('installments');

  Stream<List<DebtRecord>> watchDebts() => _debts.snapshots().map(
        (snapshot) => snapshot.docs.map(DebtRecord.fromDoc).toList()
          ..sort((a, b) {
            if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
            return (a.nextDueDate ?? a.createdAt)
                .compareTo(b.nextDueDate ?? b.createdAt);
          }),
      );

  Future<void> saveDebt({
    String? id,
    required String partyName,
    required double amount,
    required DebtDirection direction,
    required DateTime startDate,
    required int durationMonths,
    required int intervalMonths,
    String notes = '',
    bool isAdvance = false,
  }) async {
    final name = partyName.trim();
    if (name.isEmpty) throw Exception('أدخل اسم الشخص');
    if (!amount.isFinite || amount <= 0) {
      throw Exception('أدخل مبلغ الدين بصورة صحيحة');
    }
    if (durationMonths <= 0 || intervalMonths <= 0) {
      throw Exception('حدد مدة وتكرارًا صحيحين');
    }
    if (intervalMonths > durationMonths) {
      throw Exception('فترة التكرار لا يمكن أن تتجاوز مدة الدين');
    }
    final reference = id == null ? _debts.doc() : _debts.doc(id);
    final data = <String, dynamic>{
      'ownerUid': uid,
      'partyName': name,
      'amount': amount,
      'direction': direction.name,
      'type': isAdvance ? 'advance' : 'debt',
      'startDate': Timestamp.fromDate(startDate),
      'durationMonths': durationMonths,
      'intervalMonths': intervalMonths,
      'notes': notes.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (id == null) {
      data['paidInstallments'] = 0;
      data['createdAt'] = Timestamp.now();
    }
    await _saveCommitment(reference, data, isPlan: false, isNew: id == null);
  }

  Future<void> deleteDebt(String id) => _completeOfflineFirst(
        _debts.doc(id).delete(),
        operation: 'delete-debt',
      );

  Stream<List<InstallmentPlanRecord>> watchInstallmentPlans() =>
      _installments.snapshots().map(
            (snapshot) =>
                snapshot.docs.map(InstallmentPlanRecord.fromDoc).toList()
                  ..sort((a, b) {
                    if (a.isCompleted != b.isCompleted) {
                      return a.isCompleted ? 1 : -1;
                    }
                    return (a.nextDueDate ?? a.createdAt)
                        .compareTo(b.nextDueDate ?? b.createdAt);
                  }),
          );

  Future<void> saveInstallmentPlan({
    String? id,
    required String itemName,
    required String merchantName,
    required double totalAmount,
    required double downPayment,
    required DateTime startDate,
    required int durationMonths,
    required int intervalMonths,
    String notes = '',
  }) async {
    final item = itemName.trim();
    if (item.isEmpty) throw Exception('أدخل اسم الشيء الذي اشتريته');
    if (!totalAmount.isFinite || totalAmount <= 0) {
      throw Exception('أدخل السعر الكلي بصورة صحيحة');
    }
    if (!downPayment.isFinite ||
        downPayment < 0 ||
        downPayment >= totalAmount) {
      throw Exception('يجب أن تكون الدفعة الأولى أقل من السعر الكلي');
    }
    if (durationMonths <= 0 || intervalMonths <= 0) {
      throw Exception('حدد مدة وتكرارًا صحيحين');
    }
    if (intervalMonths > durationMonths) {
      throw Exception('فترة التكرار لا يمكن أن تتجاوز مدة الأقساط');
    }
    final reference = id == null ? _installments.doc() : _installments.doc(id);
    final data = <String, dynamic>{
      'ownerUid': uid,
      'itemName': item,
      'merchantName': merchantName.trim(),
      'totalAmount': totalAmount,
      'downPayment': downPayment,
      'startDate': Timestamp.fromDate(startDate),
      'durationMonths': durationMonths,
      'intervalMonths': intervalMonths,
      'notes': notes.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (id == null) {
      data['paidInstallments'] = 0;
      data['createdAt'] = Timestamp.now();
    }
    await _saveCommitment(reference, data, isPlan: true, isNew: id == null);
  }

  Future<void> _saveCommitment(
      DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> data,
      {required bool isPlan, required bool isNew}) async {
    if (isNew) {
      await _completeOfflineFirst(
          ref.set({...data, 'paidBeforeHistory': 0, 'payments': []}),
          operation: 'create-commitment');
      return;
    }
    await _db.runTransaction((tx) async {
      final doc = await tx.get(ref);
      if (!doc.exists) throw Exception('لم يعد السجل موجودًا');
      final old = doc.data()!;
      final paid = isPlan
          ? InstallmentPlanRecord.fromMap(ref.id, old).scheduledPaidAmount
          : DebtRecord.fromMap(ref.id, old).scheduledPaidAmount;
      final principal = isPlan
          ? (data['totalAmount'] as double) - (data['downPayment'] as double)
          : data['amount'] as double;
      if (principal + 0.000001 < paid) {
        throw Exception(
            'لا يمكن أن يكون المبلغ أقل من مجموع التسديدات المسجلة');
      }
      tx.update(ref,
          {...data, 'paidBeforeHistory': old['paidBeforeHistory'] ?? paid});
    });
  }

  Future<void> recordCommitmentPayment(
      {required String ownerUid,
      required String id,
      required bool isPlan,
      required CommitmentPayment payment}) async {
    if (uid != ownerUid) throw Exception('تغيرت الجلسة؛ أعد فتح الصفحة');
    if (!payment.amount.isFinite || payment.amount <= 0) {
      throw Exception('أدخل مبلغًا صحيحًا أكبر من صفر');
    }
    final today = DateTime.now();
    if (payment.date
        .isAfter(DateTime(today.year, today.month, today.day, 23, 59, 59))) {
      throw Exception('تاريخ التسديد لا يمكن أن يكون في المستقبل');
    }
    final ref = users
        .doc(ownerUid)
        .collection(isPlan ? 'installments' : 'debts')
        .doc(id);
    await _db.runTransaction((tx) async {
      final doc = await tx.get(ref);
      if (!doc.exists) throw Exception('لم يعد السجل موجودًا');
      final update = commitmentPaymentUpdate(doc.data()!,
          isPlan: isPlan, payment: payment);
      if (update.isNotEmpty) {
        tx.update(ref, {...update, 'updatedAt': FieldValue.serverTimestamp()});
      }
    });
  }

  Future<void> undoCommitmentPayment(
      {required String ownerUid,
      required String id,
      required bool isPlan,
      required String paymentId}) async {
    if (uid != ownerUid) throw Exception('تغيرت الجلسة؛ أعد فتح الصفحة');
    final ref = users
        .doc(ownerUid)
        .collection(isPlan ? 'installments' : 'debts')
        .doc(id);
    await _db.runTransaction((tx) async {
      final doc = await tx.get(ref);
      if (!doc.exists) throw Exception('لم يعد السجل موجودًا');
      final update = commitmentUndoUpdate(doc.data()!,
          isPlan: isPlan, paymentId: paymentId);
      tx.update(ref, {...update, 'updatedAt': FieldValue.serverTimestamp()});
    });
  }

  Future<void> deleteInstallmentPlan(String id) => _completeOfflineFirst(
        _installments.doc(id).delete(),
        operation: 'delete-installment-plan',
      );
}
