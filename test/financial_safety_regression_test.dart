// Regression tests against the real repository with fake storage.
// Contention is covered separately by the real Firestore emulator.
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';

void main() {
  late FakeFirebaseFirestore db;
  late AppRepository repo;
  late AppRepository second;
  late ExpenseListRecord list;
  late ExpenseRecord expense;
  setUp(() async {
    db = FakeFirebaseFirestore();
    AppRepository client() => AppRepository(
        firestore: db,
        auth:
            MockFirebaseAuth(mockUser: MockUser(uid: 'owner'), signedIn: true));
    repo = client();
    second = client();
    await db.doc('users/owner').set({
      'accountIds': ['a']
    });
    await db.doc('accounts/a').set({'ownerUid': 'owner', 'totalExpenses': 20});
    await db.doc('accounts/a/lists/l').set(
        {'name': 'L', 'kind': 'regular', 'total': 20, 'createdByUid': 'owner'});
    await db
        .doc('accounts/a/treasuries/t')
        .set({'ownerUid': 'owner', 'balance': 80});
    await db.doc('accounts/a/expenses/e').set({
      'itemName': 'bag',
      'listId': 'l',
      'kind': 'regular',
      'total': 20,
      'unitPrice': 20,
      'quantity': 1,
      'settled': false,
      'treasuryId': 't',
      'createdByUid': 'owner'
    });
    list = ExpenseListRecordMapper.fromDoc(
        await db.doc('accounts/a/lists/l').get());
    expense = ExpenseRecordMapper.fromDoc(
        await db.doc('accounts/a/expenses/e').get());
  });
  Future<num> balance() async =>
      (await db.doc('accounts/a/treasuries/t').get())['balance'] as num;

  test('P1 repeated expense deletion refunds only once', () async {
    await repo.deleteExpense(accountId: 'a', list: list, expense: expense);
    await second.deleteExpense(accountId: 'a', list: list, expense: expense);
    final actual = await balance();

    expect(actual, 100);
    expect((await db.doc('accounts/a/lists/l').get())['total'], 0);
  });
  test('P1 edit from stale second client keeps totals equal to stored expense',
      () async {
    Future<void> edit(AppRepository r, double price) => r.updateExpense(
        accountId: 'a',
        list: list,
        expense: expense,
        itemName: 'bag',
        unitPrice: price,
        quantity: 1,
        date: DateTime(2026),
        treasuryId: 't',
        partySide: 'عليه');
    await edit(repo, 30);
    await edit(second, 40);
    final total = (await db.doc('accounts/a/lists/l').get())['total'];

    expect(total, 40);
  });
  test('P1 deleting spent received advance cannot produce negative cash',
      () async {
    await db.doc('accounts/a/treasuries/t').update({'balance': 10});
    await db.doc('accounts/a/advances/v').set({
      'amount': 100,
      'direction': 'received',
      'treasuryId': 't',
      'createdByUid': 'owner'
    });
    final advance =
        MoneyOperation.fromDoc(await db.doc('accounts/a/advances/v').get());
    try {
      await repo.deleteAdvance(accountId: 'a', advance: advance);
    } catch (_) {}

    expect(await balance(), greaterThanOrEqualTo(0));
  });
  test('account purchases can take a treasury below zero', () async {
    await repo.addExpense(
        accountId: 'a',
        list: list,
        itemName: 'bag',
        unitPrice: 90,
        quantity: 1,
        date: DateTime(2026),
        treasuryId: 't');
    expect(await balance(), -10);
    expect((await db.collection('accounts/a/expenses').get()).docs.length, 2);
    expect((await db.doc('accounts/a/lists/l').get())['total'], 110);
  });
  test('regular edit preserves stored treasury when UI omits it', () async {
    await repo.updateExpense(
        accountId: 'a',
        list: list,
        expense: expense,
        itemName: 'bag',
        unitPrice: 30,
        quantity: 1,
        date: DateTime(2026),
        partySide: 'عليه');
    expect(await balance(), 70);
    expect((await db.doc('accounts/a/expenses/e').get())['treasuryId'], 't');
  });
  test(
      'regular purchase changes funding source once and refunds the selected source on deletion',
      () async {
    await db
        .doc('accounts/a/treasuries/client')
        .set({'ownerUid': 'client', 'balance': 100});
    Future<void> change(AppRepository actor) => actor.updateExpense(
        accountId: 'a',
        list: list,
        expense: expense,
        itemName: 'bag',
        unitPrice: 30,
        quantity: 1,
        date: DateTime(2026),
        treasuryId: 'client',
        partySide: 'عليه');
    await change(repo);
    await change(second);
    expect(await balance(), 100);
    expect((await db.doc('accounts/a/treasuries/client').get())['balance'], 70);
    final stored = ExpenseRecordMapper.fromDoc(
        await db.doc('accounts/a/expenses/e').get());
    await repo.deleteExpense(accountId: 'a', list: list, expense: stored);
    expect(await balance(), 100);
    expect(
        (await db.doc('accounts/a/treasuries/client').get())['balance'], 100);
  });
  test(
      'changing the funding treasury refunds the old fund and records the deficit',
      () async {
    await db
        .doc('accounts/a/treasuries/client')
        .set({'ownerUid': 'client', 'balance': 5});
    await repo.updateExpense(
        accountId: 'a',
        list: list,
        expense: expense,
        itemName: 'bag',
        unitPrice: 30,
        quantity: 1,
        date: DateTime(2026),
        treasuryId: 'client',
        partySide: 'عليه');
    expect(await balance(), 100);
    expect(
        (await db.doc('accounts/a/treasuries/client').get())['balance'], -25);
    expect((await db.doc('accounts/a/expenses/e').get())['total'], 30);
  });
  test(
      'explicitly linking an old unfunded purchase charges its full amount once',
      () async {
    await db.doc('accounts/a/expenses/e').update({'treasuryId': null});
    await db.doc('accounts/a/treasuries/t').update({'balance': 100});
    await repo.updateExpense(
        accountId: 'a',
        list: list,
        expense: expense,
        itemName: 'bag',
        unitPrice: 20,
        quantity: 1,
        date: DateTime(2026),
        treasuryId: 't',
        partySide: 'عليه');
    await second.updateExpense(
        accountId: 'a',
        list: list,
        expense: expense,
        itemName: 'bag',
        unitPrice: 20,
        quantity: 1,
        date: DateTime(2026),
        treasuryId: 't',
        partySide: 'عليه');
    expect(await balance(), 80);
    expect((await db.doc('accounts/a').get())['totalExpenses'], 20);
  });
  test('stale expense cannot be deleted after moving to another list',
      () async {
    await db.doc('accounts/a/expenses/e').update({'listId': 'other'});
    await expectLater(
        repo.deleteExpense(accountId: 'a', list: list, expense: expense),
        throwsStateError);
    expect(await balance(), 80);
    expect((await db.doc('accounts/a/expenses/e').get()).exists, true);
  });
  test('received advance rejects negative and nonfinite amounts', () async {
    for (final amount in [-10.0, double.nan, double.infinity]) {
      await expectLater(
          repo.addReceivedAdvance(
              accountId: 'a',
              personOrSource: 'test',
              amount: amount,
              date: DateTime(2026)),
          throwsArgumentError);
    }
    expect(await balance(), 80);
  });
  test(
      'balance refund creates one immutable audit entry despite repeated deletion',
      () async {
    await repo.deleteExpense(accountId: 'a', list: list, expense: expense);
    await repo.deleteExpense(accountId: 'a', list: list, expense: expense);
    final entries =
        await db.collection('accounts/a/treasuries/t/balance_entries').get();
    expect(entries.docs.length, 1);
    final entry = entries.docs.single.data();
    expect(entry['previousBalance'], 80);
    expect(entry['balance'], 100);
    expect(entry['delta'], 20);
    expect(entry['revision'], 1);
    expect(entry['actorUid'], 'owner');
    expect(entry['references'], contains('accounts/a/expenses/e'));
  });
  test('deleting a list refunds its purchases once and leaves ledger evidence',
      () async {
    await repo.deleteList('a', 'l');
    await repo.deleteList('a', 'l');
    expect(await balance(), 100);
    expect((await db.doc('accounts/a/lists/l').get()).exists, false);
    expect((await db.doc('accounts/a/expenses/e').get()).exists, false);
    expect(
        (await db.collection('accounts/a/treasuries/t/balance_entries').get())
            .docs
            .length,
        1);
  });
  test(
      'wallet reset records one adjustment across retries and archiving preserves lists',
      () async {
    final wallet = db.doc('users/owner/wallets/personal');
    await wallet.set({'balance': 12.5, 'dataVersion': 2});
    await wallet
        .collection('lists')
        .doc('old')
        .set({'name': 'Old', 'total': 5});
    await wallet
        .collection('expenses')
        .doc('purchase')
        .set({'listId': 'old', 'total': 5});
    await repo.resetWalletBalance();
    await repo.resetWalletBalance();
    expect((await wallet.get())['balance'], 0);
    expect(
        (await wallet.collection('transactions').get()).docs.single['amount'],
        12.5);
    expect(
        (await wallet.collection('balance_entries').get()).docs.single['delta'],
        -12.5);
    await repo.setWalletListArchived('old', true);
    expect(await repo.watchWalletLists().first, isEmpty);
    expect((await repo.watchWalletLists(archived: true).first).single.total, 5);
    expect((await wallet.collection('expenses').doc('purchase').get()).exists,
        true);
    await repo.setWalletListArchived('old', false);
    expect((await repo.watchWalletLists().first).single.id, 'old');
  });

  test('locked list rejects new purchases without changing money', () async {
    await db.doc('accounts/a/lists/l').update({'deleting': true});
    await expectLater(
        repo.addExpense(
            accountId: 'a',
            list: list,
            itemName: 'bag',
            unitPrice: 5,
            quantity: 1,
            date: DateTime(2026),
            treasuryId: 't'),
        throwsStateError);
    expect(await balance(), 80);
  });
}
