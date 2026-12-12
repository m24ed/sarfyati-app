import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/financial_commitment_models.dart';

void main() {
  test('debt schedule calculates recurring payments and next due date', () {
    final debt = DebtRecord(
      id: 'd1',
      partyName: 'أحمد',
      amount: 1200000,
      direction: DebtDirection.owedToMe,
      startDate: DateTime(2026, 1, 31),
      durationMonths: 24,
      intervalMonths: 2,
      paidInstallments: 1,
      createdAt: DateTime(2026),
    );
    expect(debt.installmentCount, 12);
    expect(debt.installmentAmount, 100000);
    expect(debt.remainingAmount, 1100000);
    expect(debt.nextDueDate, DateTime(2026, 3, 31));
  });

  test('legacy debts remain debts and new records can be advances', () {
    final legacy = DebtRecord.fromMap('old', {
      'partyName': 'قديم',
      'amount': 100,
      'startDate': DateTime(2026),
      'createdAt': DateTime(2026),
    });
    final advance = DebtRecord.fromMap('new', {
      'partyName': 'سلفة',
      'amount': 100,
      'type': 'advance',
      'startDate': DateTime(2026),
      'createdAt': DateTime(2026),
    });
    expect(legacy.isAdvance, isFalse);
    expect(advance.isAdvance, isTrue);
  });

  test('calendar month calculation clamps end-of-month dates', () {
    expect(addCalendarMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
  });

  test('installment plan includes down payment and completes safely', () {
    final plan = InstallmentPlanRecord(
      id: 'p1',
      itemName: 'هاتف',
      merchantName: 'المتجر',
      totalAmount: 1300000,
      downPayment: 100000,
      startDate: DateTime(2026, 1, 1),
      durationMonths: 12,
      intervalMonths: 1,
      paidInstallments: 12,
      createdAt: DateTime(2026),
    );
    expect(plan.installmentAmount, 100000);
    expect(plan.remainingAmount, 0);
    expect(plan.isCompleted, isTrue);
    expect(plan.nextDueDate, isNull);
  });
}
