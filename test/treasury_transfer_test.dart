import 'package:sarfiyat_app/features/wallet/data/wallet_transaction_mapper.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/memory_transfer_intents.dart';
import 'package:sarfiyat_app/features/wallet/data/transfer_intent_store.dart';
import 'package:sarfiyat_app/data/app_repository.dart';

void main() {
  late FakeFirebaseFirestore db;
  late AppRepository repo;
  late MemoryTransferIntents intents;
  AppRepository restart() => AppRepository(
      firestore: db,
      transferIntents: intents,
      auth: MockFirebaseAuth(mockUser: MockUser(uid: 'alice'), signedIn: true));
  setUp(() async {
    db = FakeFirebaseFirestore();
    intents = MemoryTransferIntents();
    repo = restart();
    await db
        .doc('accounts/a/treasuries/t')
        .set({'ownerUid': 'alice', 'balance': 100});
    await db
        .doc('users/alice/wallets/personal')
        .set({'balance': 50, 'dataVersion': 2});
  });
  Future<double> balance(String p) async =>
      ((await db.doc(p).get()).data()!['balance'] as num).toDouble();
  Future<void> transfer(double amount, {bool toWallet = true}) =>
      repo.transferTreasuryWallet(
          accountId: 'a', treasuryId: 't', amount: amount, toWallet: toWallet);
  test('transfers conserve total and write both records', () async {
    await transfer(30);
    expect(await balance('accounts/a/treasuries/t'), 70);
    expect(await balance('users/alice/wallets/personal'), 80);
    final entries =
        await db.collection('users/alice/wallets/personal/transactions').get();
    expect(entries.docs.length, 1);
    expect(
        (await db
                .doc(
                    'accounts/a/operations/${entries.docs.single['relatedOperationId']}')
                .get())
            .exists,
        true);
    await transfer(20, toWallet: false);
    expect(await balance('accounts/a/treasuries/t'), 90);
    expect(await balance('users/alice/wallets/personal'), 60);
  });
  test('insufficient source funds leave balances and records unchanged',
      () async {
    await expectLater(transfer(101), throwsException);
    await expectLater(transfer(51, toWallet: false), throwsException);
    expect(await balance('accounts/a/treasuries/t'), 100);
    expect(await balance('users/alice/wallets/personal'), 50);
    expect((await db.collection('accounts/a/operations').get()).docs, isEmpty);
  });
  test('rejects zero, negative, NaN and infinity', () async {
    for (final amount in [0.0, -1.0, double.nan, double.infinity]) {
      await expectLater(transfer(amount), throwsArgumentError);
    }
    expect(await balance('accounts/a/treasuries/t'), 100);
  });
  test('cannot transfer another users treasury', () async {
    await db.doc('accounts/a/treasuries/t').update({'ownerUid': 'bob'});
    await expectLater(transfer(20), throwsStateError);
    expect(await balance('users/alice/wallets/personal'), 50);
  });
  test('upgrading an old wallet preserves its money', () async {
    await db.doc('users/alice/wallets/personal').set({'balance': 345});
    await transfer(5);
    expect(await balance('users/alice/wallets/personal'), 350);
    expect(
        (await db.doc('users/alice/wallets/personal').get())['dataVersion'], 2);
  });
  test('deleting a transfer restores both balances once, in either direction',
      () async {
    for (final toWallet in [true, false]) {
      await transfer(20, toWallet: toWallet);
      final docs = await db
          .collection('users/alice/wallets/personal/transactions')
          .get();
      final entry = WalletTransactionMapper.fromDoc(docs.docs.single);
      await repo.deleteWalletTransaction(entry);
      await repo.deleteWalletTransaction(entry);
      expect(await balance('accounts/a/treasuries/t'), 100);
      expect(await balance('users/alice/wallets/personal'), 50);
      final receipts =
          (await db.collection('accounts/a/operations').get()).docs;
      expect(receipts.every((doc) => doc['status'] == 'reversed'), isTrue);
    }
  });
  test('cannot reverse a transfer after its source refund balance was spent',
      () async {
    await transfer(20);
    final docs =
        await db.collection('users/alice/wallets/personal/transactions').get();
    await db.doc('users/alice/wallets/personal').update({'balance': 0});
    await expectLater(
        repo.deleteWalletTransaction(
            WalletTransactionMapper.fromDoc(docs.docs.single)),
        throwsStateError);
    expect(await balance('accounts/a/treasuries/t'), 80);
    expect((await db.collection('accounts/a/operations').get()).docs.length, 1);
  });
  test('duplicate concurrent submission does not execute twice', () async {
    final first = transfer(25);
    await expectLater(transfer(25), throwsStateError);
    await first;
    expect(await balance('accounts/a/treasuries/t'), 75);
    expect((await db.collection('accounts/a/operations').get()).docs.length, 1);
  });
  for (final missing in ['accountId','treasuryId','relatedOperationId','operation','previously removed']) {
    test('historical transfer with missing $missing is never estimated',() async {
      final data = <String,dynamic>{'type':'transfer_to_treasury','amount':5,'accountId':'a',
        'treasuryId':'t','relatedOperationId':'op','date':DateTime(2020)}..remove(missing);
      final movement=db.doc('users/alice/wallets/personal/transactions/old');
      if (missing != 'previously removed') await movement.set(data);
      if (missing != 'operation') {
        await db.doc('accounts/a/operations/op').set({'type':'transfer','amount':5,'createdByUid':'alice'});
      }
      final requested=WalletTransactionMapper.fromMap('old',data);
      await expectLater(repo.deleteWalletTransaction(requested),throwsA(isA<LegacyTransferNotSafelyReversible>()));
      expect(await balance('users/alice/wallets/personal'),50);
      expect(await balance('accounts/a/treasuries/t'),100);
    });
  }
  test('service restart reconciles an acknowledged commit using the saved ID',
      () async {
    intents.loseAcknowledgement = true;
    await expectLater(transfer(20), throwsStateError);
    final id = intents.pending['alice']!.id;
    repo = restart();
    await transfer(20);
    expect(intents.pending, isEmpty);
    for (final payload in [
      (21.0, true, 'a', 't'),
      (20.0, false, 'a', 't'),
      (20.0, true, 'a', 'other'),
      (20.0, true, 'other', 't')
    ]) {
      await expectLater(
          repo.transferTreasuryWallet(
              operationId: id,
              accountId: payload.$3,
              treasuryId: payload.$4,
              amount: payload.$1,
              toWallet: payload.$2),
          throwsA(isA<TransferConflict>()));
    }
    expect(await balance('users/alice/wallets/personal'), 70);
    expect((await db.collection('accounts/a/operations').get()).docs.length, 1);
    expect(
        (await db
                .collection('users/alice/wallets/personal/balance_entries')
                .get())
            .docs
            .single
            .id,
        'xfer2_posted_$id');
  });

  test('rejected explicit reuse leaves the next transfer available', () async {
    await repo.transferTreasuryWallet(accountId:'a',treasuryId:'t',amount:10,toWallet:true,operationId:'first');
    await expectLater(repo.transferTreasuryWallet(accountId:'a',treasuryId:'t',amount:11,toWallet:true,operationId:'first'),throwsA(isA<TransferConflict>()));
    expect(intents.pending,isEmpty);
    await transfer(4);
    expect(await balance('users/alice/wallets/personal'),64);
  });
  test('conflicting server receipt preserves the pending transfer identity',
      () async {
    intents.loseAcknowledgement = true;
    await expectLater(transfer(20), throwsStateError);
    final id = intents.pending['alice']!.id;
    final receipt = db.doc('accounts/a/operations/$id');
    await receipt.update({'amount': 21});
    repo = restart();
    await expectLater(transfer(20), throwsA(isA<TransferConflict>()));
    expect(intents.pending['alice']?.id, id);
    expect(await balance('users/alice/wallets/personal'), 70);
    expect((await db.collection('accounts/a/operations').get()).size, 1);
  });
}

