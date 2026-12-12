import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';

void main() {
  test('main lists keep saved order and legacy lists use creation order', () {
    final first = ExpenseListRecord(
      id: 'first-list',
      name: 'القائمة الأولى',
      kind: ListKind.regular,
      createdByUid: 'owner',
      total: 0,
      createdAt: DateTime(2026, 7, 1),
    );
    final second = ExpenseListRecord(
      id: 'second-list',
      name: 'القائمة الثانية',
      kind: ListKind.regular,
      createdByUid: 'owner',
      total: 0,
      createdAt: DateTime(2026, 7, 2),
    );

    expect(
      sortListsForDisplay([second, first]).map((item) => item.id),
      ['first-list', 'second-list'],
    );
    expect(
      sortListsForDisplay([
        ExpenseListRecord(
          id: first.id,
          name: first.name,
          kind: first.kind,
          createdByUid: first.createdByUid,
          total: first.total,
          createdAt: first.createdAt,
          sortOrder: 1,
        ),
        ExpenseListRecord(
          id: second.id,
          name: second.name,
          kind: second.kind,
          createdByUid: second.createdByUid,
          total: second.total,
          createdAt: second.createdAt,
          sortOrder: 0,
        ),
      ]).map((item) => item.id),
      ['second-list', 'first-list'],
    );
  });

  test('legacy sublists use creation order and saved order takes precedence',
      () {
    final first = SublistRecord(
      id: 'first',
      name: 'القائمة الأولى',
      createdByUid: 'owner',
      total: 0,
      createdAt: DateTime(2026, 7, 1),
    );
    final second = SublistRecord(
      id: 'second',
      name: 'القائمة الثانية',
      createdByUid: 'owner',
      total: 0,
      createdAt: DateTime(2026, 7, 2),
    );

    expect(
      sortSublistsForDisplay([second, first]).map((item) => item.id),
      ['first', 'second'],
    );
    expect(
      sortSublistsForDisplay([
        SublistRecord(
          id: first.id,
          name: first.name,
          createdByUid: first.createdByUid,
          total: first.total,
          createdAt: first.createdAt,
          sortOrder: 1,
        ),
        SublistRecord(
          id: second.id,
          name: second.name,
          createdByUid: second.createdByUid,
          total: second.total,
          createdAt: second.createdAt,
          sortOrder: 0,
        ),
      ]).map((item) => item.id),
      ['second', 'first'],
    );
  });

  test('expenses keep the sequence in which they were added', () {
    final banana = ExpenseRecord(
      id: 'banana',
      itemName: 'كارتون موز',
      unitPrice: 1000,
      quantity: 1,
      total: 1000,
      date: DateTime(2026, 7, 20),
      createdAt: DateTime(2026, 7, 28, 10),
      createdByUid: 'owner',
      settled: false,
      treasuryId: null,
    );
    final milk = ExpenseRecord(
      id: 'milk',
      itemName: 'كارتون حليب',
      unitPrice: 2000,
      quantity: 1,
      total: 2000,
      date: DateTime(2026, 7, 10),
      createdAt: DateTime(2026, 7, 28, 11),
      createdByUid: 'owner',
      settled: false,
      treasuryId: null,
    );

    expect(
      sortExpensesByCreation([milk, banana]).map((item) => item.itemName),
      ['كارتون موز', 'كارتون حليب'],
    );
  });
}
