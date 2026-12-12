import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';

void main() {
  final older = DateTime(2026, 9, 1, 10);
  final newer = DateTime(2026, 9, 1, 11);

  test('wallet lists are ordered by creation time, newest first', () {
    final lists = sortListsByCreationNewest([
      ExpenseListRecord(
        id: 'older',
        name: 'القديمة',
        kind: ListKind.regular,
        createdByUid: 'user',
        total: 0,
        createdAt: older,
        lastActivityAt: newer.add(const Duration(days: 2)),
      ),
      ExpenseListRecord(
        id: 'newer',
        name: 'الجديدة',
        kind: ListKind.regular,
        createdByUid: 'user',
        total: 0,
        createdAt: newer,
        lastActivityAt: newer,
      ),
    ]);

    expect(lists.map((item) => item.id), ['newer', 'older']);
  });

  test('wallet purchases are ordered by time added, newest first', () {
    ExpenseRecord purchase(String id, DateTime addedAt) => ExpenseRecord(
          id: id,
          itemName: id,
          unitPrice: 1,
          quantity: 1,
          total: 1,
          date: DateTime(2025),
          createdByUid: 'user',
          settled: false,
          treasuryId: null,
          createdAt: addedAt,
        );

    final purchases = sortExpensesByCreationNewest([
      purchase('older', older),
      purchase('newer', newer),
    ]);

    expect(purchases.map((item) => item.id), ['newer', 'older']);
  });

  test('wallet movements use creation time instead of operation date', () {
    final movements = sortWalletTransactionsByCreationNewest([
      WalletTransactionRecord(
        id: 'added-first',
        title: 'الأولى',
        amount: 1,
        type: 'deposit',
        date: DateTime(2026, 12),
        createdAt: older,
        source: 'اختبار',
      ),
      WalletTransactionRecord(
        id: 'added-last',
        title: 'الأخيرة',
        amount: 1,
        type: 'deposit',
        date: DateTime(2025),
        createdAt: newer,
        source: 'اختبار',
      ),
    ]);

    expect(movements.map((item) => item.id), ['added-last', 'added-first']);
  });
}
