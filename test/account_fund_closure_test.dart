import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/core/finance/shared_fund.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FundClosureStore store;
  late AppRepository repo;
  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = AppRepository(
        firestore: db,
        auth:
            MockFirebaseAuth(mockUser: MockUser(uid: 'alice'), signedIn: true));
    store = FundClosureStore(repo);
    for (final id in ['a', 'b']) {
      await db.doc('accounts/$id').set({
        'name': id,
        'ownerUid': 'alice',
        'totalExpenses': id == 'a' ? 30 : 0,
        'summaryClosed': false
      });
      await db
          .doc('accounts/$id/treasuries/f')
          .set({'ownerUid': 'alice', 'balance': id == 'a' ? 70 : 20});
      await db.doc('accounts/$id/advances/old').set({
        'direction': 'received',
        'clientUid': 'alice',
        'amount': id == 'a' ? 100 : 20
      });
    }
  });
  Future<void> transfer() => store.apply(
      accountId: 'a',
      summary: (received: 100, expenses: 30),
      expectedBalance: 70,
      disposition: FundDisposition.transfer,
      destinationId: 'b');
  Future<num> balance(String id) async =>
      (await db.doc('accounts/$id/treasuries/f').get()).get('balance') as num;
  test(
      'keep actual balance and transfer to a newly created account later without changing summary',
      () async {
    await db.doc('accounts/a/treasuries/f').update({'balance': 45});
    await store.apply(
        accountId: 'a',
        expectedBalance: 45,
        summary: (received: 100, expenses: 30),
        disposition: FundDisposition.keep);
    expect(await balance('a'), 45);
    final before = await db.doc('accounts/a').get();
    expect(before.get('finalSummary'), 70);
    await db.doc('accounts/c').set({'ownerUid': 'alice', 'name': 'C'});
    await db
        .doc('accounts/c/treasuries/f')
        .set({'ownerUid': 'alice', 'balance': 0});
    Future<void> later() => store.apply(
        accountId: 'a',
        expectedBalance: 45,
        summary: null,
        disposition: FundDisposition.transfer,
        destinationId: 'c');
    await later();
    expect(await balance('c'), 45);
    expect(await balance('a'), 0);
    final after = await db.doc('accounts/a').get();
    expect(after.get('summaryClosedAt'), before.get('summaryClosedAt'));
    expect(after.get('finalSummary'), 70);
    await expectLater(later(), throwsException);
  });
  test(
      'a legacy closed account can reset its balance while preserving its final result',
      () async {
    await db
        .doc('accounts/a')
        .update({'summaryClosed': true, 'finalSummary': 120});
    await store.apply(
        accountId: 'a',
        expectedBalance: 70,
        summary: null,
        disposition: FundDisposition.reset);
    expect(await balance('a'), 0);
    expect((await db.doc('accounts/a').get()).get('finalSummary'), 120);
  });
  test('transfer credits only the destination and cannot replay', () async {
    await transfer();
    expect(await balance('a'), 0);
    expect(await balance('b'), 90);
    expect((await db.doc('accounts/a').get()).get('finalSummary'), 70);
    for (final id in ['a', 'b']) {
      final entries = await db
          .collection('accounts/$id/treasuries/f/balance_entries')
          .get();
      expect(entries.docs.single.get('delta'), id == 'a' ? -70 : 70);
      expect(
          (await db
                  .doc(
                      'accounts/$id/advances/${entries.docs.single.get('sourceId')}')
                  .get())
              .exists,
          isTrue);
    }
    await expectLater(transfer(), throwsException);
    expect(await balance('b'), 90);
  });
  test('reset keeps the receipt and does not move funds', () async {
    await store.apply(
        accountId: 'a',
        summary: (received: 100, expenses: 30),
        expectedBalance: 70,
        disposition: FundDisposition.reset);
    expect(await balance('a'), 0);
    expect(await balance('b'), 20);
    expect((await db.doc('accounts/a/advances/old').get()).get('amount'), 100);
    expect((await db.doc('accounts/a').get()).get('fundDisposition'), 'reset');
    await expectLater(
        repo.addReceivedAdvance(
            accountId: 'a',
            personOrSource: 'x',
            amount: 10,
            date: DateTime.now()),
        throwsException);
  });
  for (final change in [
    {'ownerUid': 'bob'},
    {'summaryClosed': true},
    {'archived': true}
  ]) {
    test('reject invalid destination $change without partial closing',
        () async {
      await db.doc('accounts/b').update(change);
      await expectLater(transfer(), throwsException);
      expect(await balance('a'), 70);
      expect((await db.doc('accounts/a').get()).get('summaryClosed'), false);
    });
  }
  test('reject stale amounts and unauthorized source', () async {
    await db.doc('accounts/a/treasuries/f').update({'balance': 60});
    await expectLater(transfer(), throwsException);
    await db.doc('accounts/a/treasuries/f').update({'balance': 70});
    await db.doc('accounts/a').update({'ownerUid': 'bob'});
    await expectLater(transfer(), throwsException);
    expect(await balance('b'), 20);
  });
  test('only selected account is subscribed and closed history is retained',
      () async {
    final account = FinancialAccount(
        id: 'a',
        name: 'a',
        description: '',
        ownerUid: 'alice',
        archived: false,
        totalExpenses: 30,
        createdAt: DateTime(2026),
        summaryClosed: true);
    final fund = await watchAccountFund(account,
        Stream.value([const TreasuryRecord(id: 'f', name: 'f', balance: 70)]),
        (id) {
      expect(id, 'a');
      return Stream.value([
        MoneyOperation(
            id: 'old',
            title: '',
            amount: 100,
            type: 'credit',
            date: DateTime.now(),
            source: '')
      ]);
    }).first;
    expect(fund.balance, 70);
    expect(fund.received, 100);
  });
}
