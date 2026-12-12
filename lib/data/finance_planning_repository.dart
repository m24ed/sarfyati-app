part of 'app_repository.dart';

extension FinancePlanningRepository on AppRepository {
  DocumentReference<Map<String, dynamic>> get _personalWallet =>
      users.doc(uid).collection('wallets').doc('personal');

  Stream<List<BudgetPlanRecord>> watchBudgetPlans() => _personalWallet
      .collection('budgets')
      .snapshots()
      .map((snapshot) => snapshot.docs.map(BudgetPlanRecord.fromDoc).toList()
        ..sort((a, b) => b.startsAt.compareTo(a.startsAt)));

  Future<void> saveBudgetPlan(
      {String? id,
      required double amount,
      required BudgetPeriod period,
      required DateTime startsAt,
      String category = 'الكل'}) async {
    if (amount <= 0) throw Exception('أدخل قيمة ميزانية صحيحة');
    final ref = id == null
        ? _personalWallet.collection('budgets').doc()
        : _personalWallet.collection('budgets').doc(id);
    await _completeOfflineFirst(
        ref.set({
          'ownerUid': uid,
          'amount': amount,
          'period': period.name,
          'startsAt': Timestamp.fromDate(startsAt),
          'category': category.trim().isEmpty ? 'الكل' : category.trim(),
          if (id == null) 'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)),
        operation: id == null ? 'create-budget-plan' : 'update-budget-plan');
  }

  Future<void> deleteBudgetPlan(String id) => _completeOfflineFirst(
      _personalWallet.collection('budgets').doc(id).delete(),
      operation: 'delete-budget-plan');

  Stream<List<RecurringTransactionRecord>> watchRecurringTransactions() =>
      _personalWallet.collection('recurring').snapshots().map((snapshot) =>
          snapshot.docs.map(RecurringTransactionRecord.fromDoc).toList()
            ..sort((a, b) => a.nextDate.compareTo(b.nextDate)));

  Future<void> saveRecurringTransaction(
      {String? id,
      required String title,
      required double amount,
      required RecurringKind kind,
      required RecurringFrequency frequency,
      required DateTime nextDate,
      required String category}) async {
    if (title.trim().isEmpty) throw Exception('أدخل اسم العملية الدورية');
    if (amount <= 0) throw Exception('أدخل مبلغًا صحيحًا');
    final ref = id == null
        ? _personalWallet.collection('recurring').doc()
        : _personalWallet.collection('recurring').doc(id);
    await _completeOfflineFirst(
        ref.set({
          'ownerUid': uid,
          'title': title.trim(),
          'amount': amount,
          'kind': kind.name,
          'frequency': frequency.name,
          'nextDate': Timestamp.fromDate(nextDate),
          'category': category.trim().isEmpty ? 'أخرى' : category.trim(),
          'active': true,
          if (id == null) 'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)),
        operation: id == null
            ? 'create-recurring-transaction'
            : 'update-recurring-transaction');
  }

  Future<void> setRecurringActive(String id, bool active) =>
      _completeOfflineFirst(
          _personalWallet.collection('recurring').doc(id).update(
              {'active': active, 'updatedAt': FieldValue.serverTimestamp()}),
          operation: 'toggle-recurring-transaction');
  Future<void> deleteRecurringTransaction(String id) => _completeOfflineFirst(
      _personalWallet.collection('recurring').doc(id).delete(),
      operation: 'delete-recurring-transaction');
}
