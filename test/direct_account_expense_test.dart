import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/accounts/direct_expense_list.dart';

void main() {
  test(
      'direct expenses reuse the author destination and keep private totals separate',
      () async {
    final db = FakeFirebaseFirestore();
    final repo = AppRepository(
        firestore: db,
        auth:
            MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'owner')));
    final a = db.doc('accounts/a');
    final fund = a.collection('treasuries').doc('fund');
    await a.set({'ownerUid': 'owner', 'totalExpenses': 0});
    await fund.set({'ownerUid': 'owner', 'balance': 100});
    for (final kind in [ListKind.regular, ListKind.private, ListKind.regular]) {
      final direct = DirectExpenseList('owner', kind);
      await direct.ensure(a);
      await repo.addExpense(
          accountId: 'a',
          list: direct.draft,
          itemName: 'شراء',
          quantity: 1,
          unitPrice: 10,
          date: DateTime(2026),
          treasuryId: 'fund');
    }
    expect((await a.get()).data()!['totalExpenses'], 20);
    expect((await fund.get()).data()!['balance'], 70);
    expect((await a.collection('lists').get()).size, 2);
    expect(
        (await a
                .collection('lists')
                .doc(DirectExpenseList('owner', ListKind.regular).id)
                .get())
            .data()!['total'],
        20);
    expect(DirectExpenseList('member', ListKind.regular).id,
        isNot(DirectExpenseList('owner', ListKind.regular).id));
  });
}
