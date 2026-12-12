import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/data/app_repository.dart';

void main() {
  for (final wallet in [false, true]) {
    group(wallet ? 'wallet move' : 'account move', () {
      late FakeFirebaseFirestore db;
      late AppRepository repo;
      final root = wallet ? 'users/alice/wallets/personal' : 'accounts/a';
      final entries = wallet ? 'transactions' : 'operations';
      setUp(() async {
        db = FakeFirebaseFirestore();
        repo = AppRepository(
            firestore: db,
            auth: MockFirebaseAuth(
                mockUser: MockUser(uid: 'alice'), signedIn: true));
        await db
            .doc(root)
            .set({'ownerUid': 'alice', 'balance': 80, 'totalExpenses': 50});
        for (final id in ['from', 'to']) {
          await db.doc('$root/lists/$id').set({
            'name': id,
            'kind': 'regular',
            'total': id == 'from' ? 50 : 5,
            'createdByUid': 'alice'
          });
        }
        await db.doc('$root/expenses/e').set({
          'itemName': 'كيس',
          'listId': 'from',
          'sublistId': '',
          'kind': 'regular',
          'unitPrice': 10,
          'quantity': 2,
          'total': 20,
          'date': DateTime(2026),
          'createdByUid': 'alice',
          'settled': true,
          'treasuryId': 't',
          if (wallet) 'walletTransactionId': 'op' else 'operationId': 'op'
        });
        await db.doc('$root/$entries/op').set({'source': 'from', 'amount': 20});
        await db.doc('$root/treasuries/t').set({'balance': 70});
      });
      Future<void> move({String destination = 'to'}) => repo.moveExpense(
          accountId: wallet ? null : 'a',
          expenseId: 'e',
          sourceListId: 'from',
          destinationListId: destination);
      test('moves once, preserves purchase and money, updates linked entry',
          () async {
        final before = (await db.doc('$root/expenses/e').get()).data()!;
        await move();
        final after = (await db.doc('$root/expenses/e').get()).data()!;
        for (final key in before.keys.where((key) => key != 'listId')) {
          expect(after[key], before[key], reason: key);
        }
        expect(after['listId'], 'to');
        expect((await db.doc('$root/lists/from').get())['total'], 30);
        expect((await db.doc('$root/lists/to').get())['total'], 25);
        expect((await db.doc(root).get())['balance'], 80);
        expect((await db.doc(root).get())['totalExpenses'], 50);
        expect((await db.doc('$root/treasuries/t').get())['balance'], 70);
        expect((await db.doc('$root/$entries/op').get())['source'], 'to');
        expect((await db.collection('$root/expenses').get()).docs.length, 1);
        await expectLater(move(), throwsStateError);
        expect((await db.doc('$root/lists/to').get())['total'], 25);
      });
      test('rejects missing destination, same list and incompatible kind',
          () async {
        await expectLater(move(destination: 'missing'), throwsStateError);
        await expectLater(move(destination: 'from'), throwsArgumentError);
        await db.doc('$root/lists/to').update({'kind': 'private'});
        await expectLater(move(), throwsStateError);
        expect((await db.doc('$root/lists/from').get())['total'], 50);
        expect((await db.doc('$root/expenses/e').get())['listId'], 'from');
      });
      if (!wallet) {
        test(
            'removes amount from source sublist when moving to direct expenses',
            () async {
          await db.doc('$root/expenses/e').update({'sublistId': 's'});
          await db.doc('$root/lists/from/sublists/s').set({'total': 40});
          await move();
          expect(
              (await db.doc('$root/lists/from/sublists/s').get())['total'], 20);
          expect((await db.doc('$root/expenses/e').get())['sublistId'], '');
        });
      }
    });
  }
}
