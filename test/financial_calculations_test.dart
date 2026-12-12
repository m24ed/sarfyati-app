import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/core/utils/financial_calculations.dart';

void main() {
  test('fund summary ignores wallet transfers and can become negative', () {
    final result = calculateFundSummary(
      receivedAdvancesTotal: 0,
      expensesTotal: 340000,
    );

    expect(result, -340000);
  });

  test('fund summary uses received advances as its principal value', () {
    final result = calculateFundSummary(
      receivedAdvancesTotal: 1000000,
      expensesTotal: 340000,
    );

    expect(result, 660000);
  });

  test('account expenses total excludes private expense lists', () {
    final lists = [
      ExpenseListRecord(
        id: 'regular',
        name: 'مصاريف الحساب',
        kind: ListKind.regular,
        createdByUid: 'owner',
        total: 340000,
        createdAt: DateTime(2026, 7, 30),
      ),
      ExpenseListRecord(
        id: 'private',
        name: 'مصروف خاص',
        kind: ListKind.private,
        createdByUid: 'owner',
        total: 177000,
        createdAt: DateTime(2026, 7, 30),
      ),
    ];

    expect(calculateAccountExpensesTotal(lists), 340000);
  });

  test('client balance subtracts all expenses attributed to the client', () {
    final result = calculateClientRemainingBalance(
      advancesTotal: 500000,
      attributedExpensesTotal: 177000,
    );

    expect(result, 323000);
  });

  test('client visible list total only uses their sublists and direct expenses',
      () {
    final total = calculateClientVisibleListTotal(
      visibleExpenses: [
        ExpenseRecord(
          id: 'sublist-expense',
          itemName: 'مصروف القائمة الفرعية',
          unitPrice: 177000,
          quantity: 1,
          total: 177000,
          date: DateTime(2026, 7, 30),
          createdByUid: 'client',
          settled: false,
          treasuryId: null,
        ),
        ExpenseRecord(
          id: 'direct-expense',
          itemName: 'مصروف مباشر',
          unitPrice: 23000,
          quantity: 1,
          total: 23000,
          date: DateTime(2026, 7, 30),
          createdByUid: 'client',
          settled: false,
          treasuryId: null,
        ),
      ],
    );

    expect(total, 200000);
  });

  test('sublist deletion totals expenses and refunds only unsettled funds', () {
    ExpenseRecord expense({
      required String id,
      required double total,
      required String? treasuryId,
      bool settled = false,
    }) =>
        ExpenseRecord(
          id: id,
          itemName: id,
          unitPrice: total,
          quantity: 1,
          total: total,
          date: DateTime(2026, 7, 30),
          createdByUid: 'owner',
          settled: settled,
          treasuryId: treasuryId,
        );

    final expenses = [
      expense(id: 'first', total: 100000, treasuryId: 'main'),
      expense(
        id: 'settled',
        total: 50000,
        treasuryId: 'main',
        settled: true,
      ),
      expense(id: 'second', total: 20000, treasuryId: 'secondary'),
      expense(id: 'cashless', total: 10000, treasuryId: null),
    ];

    expect(calculateExpensesTotal(expenses), 180000);
    expect(
      calculateUnsettledTreasuryRefunds(expenses),
      {'main': 100000, 'secondary': 20000},
    );
  });
}
