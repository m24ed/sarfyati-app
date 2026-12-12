import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/data/app_repository.dart';

void main() {
  for (final kind in ['regular', 'private']) {
    for (final virtual in [true, false]) {
      test(
          '$kind owner-entered purchases consume ${virtual ? 'virtual' : 'email'} client advance once',
          () async {
        final db = FakeFirebaseFirestore();
        final repo = AppRepository(
            firestore: db,
            auth: MockFirebaseAuth(
                mockUser: MockUser(uid: 'owner'), signedIn: true));
        await db
            .doc('accounts/a')
            .set({'name': 'A', 'ownerUid': 'owner', 'totalExpenses': 0});
        await db.doc('accounts/a/clients/c').set({
          'name': 'Client',
          'isVirtual': virtual,
          'uid': virtual ? null : 'client',
          'email': virtual ? '' : 'client@test.com'
        });
        await db
            .doc('accounts/a/clients/other')
            .set({'name': 'Other', 'isVirtual': true, 'email': ''});
        await db.doc('accounts/a/lists/l').set({
          'name': 'L',
          'kind': kind,
          'createdByUid': 'owner',
          'total': 0,
          'participantClientIds': ['c', 'other']
        });
        await db
            .doc('accounts/a/treasuries/main')
            .set({'ownerUid': 'owner', 'balance': 600});
        await db.doc('accounts/a/advances/advance').set({
          'clientId': 'c',
          'direction': 'granted',
          'amount': 400,
          'createdByUid': 'owner'
        });
        if (!virtual) {
          await db
              .doc('accounts/a/treasuries/client')
              .set({'ownerUid': 'client', 'balance': 400});
        }
        final account =
            FinancialAccountMapper.fromDoc(await db.doc('accounts/a').get());
        final list =
            ExpenseListRecordMapper.fromDoc(await db.doc('accounts/a/lists/l').get());
        Future<ClientAccountSummary> summary() async =>
            (await repo.loadAccountClientSummaries(account))
                .firstWhere((s) => s.client.id == 'c');
        await repo.addExpense(
            accountId: 'a',
            list: list,
            clientId: 'c',
            treasuryId: virtual ? null : 'client',
            itemName: 'purchase',
            unitPrice: 100,
            quantity: 1,
            date: DateTime(2026));
        var actual = await summary();
        expect(actual.advancesTotal, 400);
        expect(actual.expensesTotal, 100);
        expect(actual.remainingBalance, 300);
        expect(
            (await db.doc('accounts/a/treasuries/main').get())['balance'], 600);
        final other = (await repo.loadAccountClientSummaries(account))
            .firstWhere((s) => s.client.id == 'other');
        expect(other.expensesTotal, 0);
        final expense = ExpenseRecordMapper.fromDoc(
            (await db.collection('accounts/a/expenses').get()).docs.single);
        await repo.updateExpense(
            accountId: 'a',
            list: list,
            expense: expense,
            clientId: 'c',
            treasuryId: virtual ? '' : 'client',
            itemName: 'purchase',
            unitPrice: 150,
            quantity: 1,
            date: DateTime(2026),
            partySide: 'عليه');
        actual = await summary();
        expect(actual.remainingBalance, 250);
        if (!virtual) {
          expect(
              (await db.doc('accounts/a/treasuries/client').get())['balance'],
              250);
        }
        await repo.deleteExpense(accountId: 'a', list: list, expense: expense);
        expect((await summary()).remainingBalance, 400);
        expect(
            (await db.doc('accounts/a/treasuries/main').get())['balance'], 600);
        if (!virtual) {
          expect(
              (await db.doc('accounts/a/treasuries/client').get())['balance'],
              400);
        }
      });
    }
  }

  test(
      'legacy single-client parent lists include owner purchases in both kinds',
      () async {
    final db = FakeFirebaseFirestore();
    final repo = AppRepository(
        firestore: db,
        auth:
            MockFirebaseAuth(mockUser: MockUser(uid: 'owner'), signedIn: true));
    await db.doc('accounts/a').set({'ownerUid': 'owner'});
    await db
        .doc('accounts/a/clients/v')
        .set({'name': 'Virtual', 'isVirtual': true});
    await db
        .doc('accounts/a/clients/e')
        .set({'name': 'Email', 'email': 'client@test.com', 'uid': 'client'});
    for (final entry in [('regular', 'v'), ('private', 'e')]) {
      await db.doc('accounts/a/lists/${entry.$1}').set({
        'kind': entry.$1,
        'createdByUid': 'owner',
        'participantClientIds': [entry.$2]
      });
      await db
          .doc('accounts/a/advances/${entry.$1}')
          .set({'clientId': entry.$2, 'amount': 200});
      await db
          .doc('accounts/a/expenses/${entry.$1}')
          .set({'listId': entry.$1, 'createdByUid': 'owner', 'total': 70});
    }
    final result = await repo.loadAccountClientSummaries(
        FinancialAccountMapper.fromDoc(await db.doc('accounts/a').get()));
    expect(result.map((s) => s.remainingBalance), everyElement(130));
    expect(result.map((s) => s.listsCount), everyElement(1));
    await db.doc('accounts/a/expenses/private').update({'settled': true});
    expect(
        (await repo.loadAccountClientSummaries(
                FinancialAccountMapper.fromDoc(await db.doc('accounts/a').get())))
            .firstWhere((s) => s.client.id == 'e')
            .remainingBalance,
        200);
  });
  test('shared legacy purchases are not deducted fully from every client',
      () async {
    final db = FakeFirebaseFirestore();
    final repo = AppRepository(
        firestore: db,
        auth:
            MockFirebaseAuth(mockUser: MockUser(uid: 'owner'), signedIn: true));
    await db.doc('accounts/a').set({'ownerUid': 'owner'});
    for (final id in ['one', 'two']) {
      await db
          .doc('accounts/a/clients/$id')
          .set({'name': id, 'isVirtual': true});
      await db
          .doc('accounts/a/advances/$id')
          .set({'clientId': id, 'amount': 100});
    }
    await db.doc('accounts/a/lists/l').set({
      'createdByUid': 'owner',
      'participantClientIds': ['one', 'two']
    });
    await db
        .doc('accounts/a/expenses/e')
        .set({'listId': 'l', 'createdByUid': 'owner', 'total': 40});
    final account = FinancialAccountMapper.fromDoc(await db.doc('accounts/a').get());
    expect(
        (await repo.loadAccountClientSummaries(account))
            .map((s) => s.remainingBalance),
        everyElement(100));
    await db.doc('accounts/a/expenses/e').update({'clientId': 'two'});
    final summaries = await repo.loadAccountClientSummaries(account);
    expect(summaries.firstWhere((s) => s.client.id == 'one').remainingBalance,
        100);
    expect(
        summaries.firstWhere((s) => s.client.id == 'two').remainingBalance, 60);
  });
}
