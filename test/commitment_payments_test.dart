import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/financial_commitment_models.dart';
import 'package:sarfiyat_app/core/utils/commitment_payments.dart';

Map<String, dynamic> debt({int paid = 0}) => {
      'amount': 1200.0,
      'durationMonths': 12,
      'intervalMonths': 1,
      'paidInstallments': paid,
      'startDate': DateTime(2026),
      'createdAt': DateTime(2026)
    };
CommitmentPayment payment(String id, double amount) =>
    CommitmentPayment(id: id, amount: amount, date: DateTime(2026, 9, 10));
Map<String, dynamic> pay(Map<String, dynamic> data, String id, double amount,
        {bool plan = false}) =>
    {
      ...data,
      ...commitmentPaymentUpdate(data,
          isPlan: plan, payment: payment(id, amount))
    };

void main() {
  test('legacy paid amounts survive first partial payment and exact undo', () {
    final original = debt(paid: 3);
    final updated = pay(original, 'one', 25);
    final record = DebtRecord.fromMap('d', updated);
    expect(record.paidAmount, 325);
    expect(record.remainingAmount, 875);
    expect(record.completedInstallments, 3);
    expect(record.nextDueDate, DateTime(2026, 4, 1));
    expect(record.payments.single.date, DateTime(2026, 9, 10));
    final undone = {
      ...updated,
      ...commitmentUndoUpdate(updated, isPlan: false, paymentId: 'one')
    };
    expect(DebtRecord.fromMap('d', undone).paidAmount, 300);
    expect(original.containsKey('payments'), isFalse);
  });
  test(
      'partial payments accumulate and over-schedule payments advance due date',
      () {
    final first = pay(debt(), 'a', 40);
    expect(DebtRecord.fromMap('d', first).completedInstallments, 0);
    final second = pay(first, 'b', 210);
    final record = DebtRecord.fromMap('d', second);
    expect(record.paidAmount, 250);
    expect(record.completedInstallments, 2);
    expect(record.nextDueDate, DateTime(2026, 3, 1));
  });
  test('installments include down payment only once and accept full remaining',
      () {
    final data = {
      ...debt(paid: 2),
      'totalAmount': 1400.0,
      'downPayment': 200.0
    };
    final updated = pay(data, 'a', 50, plan: true);
    expect(InstallmentPlanRecord.fromMap('p', updated).paidAmount, 450);
    final finished =
        InstallmentPlanRecord.fromMap('p', pay(updated, 'b', 950, plan: true));
    expect(finished.paidAmount, 1400);
    expect(finished.remainingAmount, 0);
    expect(finished.isCompleted, isTrue);
    expect(finished.nextDueDate, isNull);
  });
  test('invalid values and stale overpayments rejected', () {
    for (final amount in [0.0, -1.0, double.nan, double.infinity, 1200.01]) {
      expect(() => pay(debt(), 'bad', amount), throwsException);
    }
    final latest = pay(debt(), 'a', 1100);
    expect(() => pay(latest, 'b', 200), throwsException);
  });
  test('retry is idempotent and conflicting retry is rejected', () {
    final data = pay(debt(), 'same', 75);
    expect(
        commitmentPaymentUpdate(data,
            isPlan: false, payment: payment('same', 75)),
        isEmpty);
    expect(() => pay(data, 'same', 80), throwsException);
  });
  test('undo targets exact last registered payment even when backdated', () {
    final data = pay(pay(debt(), 'a', 20), 'b', 30);
    expect(() => commitmentUndoUpdate(data, isPlan: false, paymentId: 'a'),
        throwsException);
    final undone = {
      ...data,
      ...commitmentUndoUpdate(data, isPlan: false, paymentId: 'b')
    };
    expect(DebtRecord.fromMap('d', undone).paidAmount, 20);
    expect(() => commitmentUndoUpdate(undone, isPlan: false, paymentId: 'b'),
        throwsException);
  });
  test('legacy fractional installments can be closed at displayed precision',
      () {
    final data = {...debt(paid: 1), 'amount': 100.0, 'durationMonths': 3};
    final record = DebtRecord.fromMap('d', pay(data, 'a', 66.67));
    expect(record.remainingAmount, 0);
    expect(record.isCompleted, isTrue);
  });
  test('changing schedule cannot reinterpret migrated historic payments', () {
    final data = pay(debt(paid: 2), 'a', 25);
    final record = DebtRecord.fromMap(
        'd', {...data, 'durationMonths': 24, 'amount': 2400.0});
    expect(record.paidAmount, 225);
  });
}
