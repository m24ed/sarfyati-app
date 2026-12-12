// Explicit release acceptance probes: failures identify unresolved blockers.
// Run separately: flutter test audit/release_safety_test.dart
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
    list = ExpenseListRecordMapper.fromDoc(await db.doc('accounts/a/lists/l').get());
    expense =
        ExpenseRecordMapper.fromDoc(await db.doc('accounts/a/expenses/e').get());
  });
  Future<num> balance() async =>
      (await db.doc('accounts/a/treasuries/t').get())['balance'] as num;

  test('P1 repeated expense deletion refunds only once', () async {
    await repo.deleteExpense(accountId: 'a', list: list, expense: expense);
    await second.deleteExpense(accountId: 'a', list: list, expense: expense);
    final actual = await balance();
    print('DELETE_TWICE balance=$actual expected=100');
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
    print('STALE_EDIT listTotal=$total storedExpense=40');
    expect(total, 40);
  });
  test('P1 simultaneous grants cannot overdraw treasury', () async {
    await db.doc('accounts/a/treasuries/t').update({'balance': 100});
    await db.doc('accounts/a/clients/c').set({'name': 'Client'});
    Future<bool> grant(AppRepository r) async {
      try {
        await r.addAdvance(
            accountId: 'a',
            clientId: 'c',
            clientName: 'Client',
            amount: 80,
            source: 'test',
            date: DateTime(2026));
        return true;
      } catch (_) {
        return false;
      }
    }

    final results = await Future.wait([grant(repo), grant(second)]);
    print('CONCURRENT_GRANTS accepted=$results balance=${await balance()}');
    expect(await balance(), greaterThanOrEqualTo(0));
    expect(results.where((x) => x).length, 1);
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
    print('DELETE_SPENT_ADVANCE balance=${await balance()}');
    expect(await balance(), greaterThanOrEqualTo(0));
  });
  test('P1 financial account deletion removes invites and other member links',
      () async {
    await db
        .doc('account_invites/invite-a')
        .set({'accountId': 'a', 'email': 'member@example.test'});
    await db.doc('users/member').set({
      'accountIds': ['a'],
      'clientIds': {'a': 'c'}
    });
    await repo.deleteAccount('a');
    final invite = (await db.doc('account_invites/invite-a').get()).exists;
    print(
        'DELETE_ACCOUNT inviteRemains=$invite memberLinks=${(await db.doc('users/member').get()).data()}');
    expect(invite, false);
    expect((await db.doc('users/member').get())['accountIds'], isEmpty);
  });
}
