import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';

void main() {
  late FakeFirebaseFirestore db;
  late AppRepository repo;
  const wallet = 'users/alice/wallets/personal';
  late ExpenseListRecord list;
  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = AppRepository(
        firestore: db,
        auth:
            MockFirebaseAuth(mockUser: MockUser(uid: 'alice'), signedIn: true));
    await db.doc(wallet).set({'balance': 80, 'dataVersion': 2});
    await db
        .doc('$wallet/lists/l')
        .set({'name': 'List', 'total': 20, 'createdByUid': 'alice'});
    await db.doc('$wallet/expenses/e').set({
      'listId': 'l',
      'total': 20,
      'unitPrice': 20,
      'quantity': 1,
      'createdByUid': 'alice',
      'walletTransactionId': 't'
    });
    await db.doc('$wallet/transactions/t').set({'amount': 20});
    list = ExpenseListRecordMapper.fromDoc(await db.doc('$wallet/lists/l').get());
  });
  test('delete uses stored amount and refund happens once with stale model',
      () async {
    final stale =
        ExpenseRecordMapper.fromMap('e', {'total': 999, 'createdByUid': 'alice'});
    await repo.deleteWalletExpense(list: list, expense: stale);
    await repo.deleteWalletExpense(list: list, expense: stale);
    expect((await db.doc(wallet).get())['balance'], 100);
    expect((await db.doc('$wallet/lists/l').get())['total'], 0);
    expect((await db.doc('$wallet/transactions/t').get()).exists, false);
  });
  test('edit uses current server amount and preserves total money', () async {
    final stale =
        ExpenseRecordMapper.fromMap('e', {'total': 999, 'createdByUid': 'alice'});
    await repo.updateWalletExpense(
        list: list,
        expense: stale,
        itemName: 'Updated',
        unitPrice: 30,
        quantity: 1,
        date: DateTime(2026));
    expect((await db.doc(wallet).get())['balance'], 70);
    expect((await db.doc('$wallet/lists/l').get())['total'], 30);
    expect((await db.doc('$wallet/transactions/t').get())['amount'], 30);
  });
  test('insufficient funds leave wallet and entries intact', () async {
    await expectLater(
        repo.addWalletExpense(
            list: list,
            itemName: 'Too much',
            unitPrice: 81,
            quantity: 1,
            date: DateTime(2026)),
        throwsException);
    expect((await db.doc(wallet).get())['balance'], 80);
    expect((await db.collection('$wallet/expenses').get()).docs.length, 1);
  });
  test('settling a stale expense twice only refunds once', () async {
    await db.doc('accounts/a/treasuries/t').set({'balance': 80});
    await db.doc('accounts/a/expenses/e').set({
      'total': 20,
      'itemName': 'Item',
      'createdByUid': 'alice',
      'settled': false,
      'treasuryId': 't'
    });
    final stale =
        ExpenseRecordMapper.fromDoc(await db.doc('accounts/a/expenses/e').get());
    await repo.settlePrivateExpense('a', stale);
    await repo.settlePrivateExpense('a', stale);
    expect((await db.doc('accounts/a/treasuries/t').get())['balance'], 100);
    expect((await db.collection('accounts/a/operations').get()).docs.length, 1);
  });
}
