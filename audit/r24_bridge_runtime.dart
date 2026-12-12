import 'package:sarfiyat_app/features/wallet/data/wallet_transaction_mapper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_contribution_errors.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/wallet/data/transfer_intent_store.dart';

// Test entry point for the loopback-only Auth and Firestore emulators.
class _LostResponse implements TransferIntentStore {
  final disk = SqliteTransferIntentStore();
  late String savedId;
  @override
  Future<TransferIntent> reserve(String actor, TransferIntent proposal,
      {required bool explicitId}) async {
    final saved = await disk.reserve(actor, proposal, explicitId: explicitId);
    savedId = saved.id;
    return saved;
  }

  @override
  Future<void> finish(String actor, String id) async =>
      throw StateError('test: response lost');
}

void check(bool ok, String step) {
  if (!ok) throw StateError(step);
}

Future<void> verifySavings(
    AppRepository repo, FirebaseFirestore db, String actor) async {
  const platform = kIsWeb ? 'desktop' : 'android';
  final wallet = db.doc('users/$actor/wallets/personal');
  final jar = 'r24_$actor';
  final date = DateTime.utc(2025, 1, 1);
  Future<num> balance(DocumentReference<Map<String, dynamic>> root) async =>
      (await root.get(const GetOptions(source: Source.server))).get('balance')
          as num;
  await repo.addWalletMoney(amount: 300, source: 'test', date: date);
  check(await balance(wallet) == 405, 'deposit');
  await repo.saveSavingsJar(
      actor,
      jar,
      {
        'title': 'Trip',
        'detail': '',
        'purpose': 'travel',
        'targetMinor': 0,
        'targetDate': null
      },
      isNew: true);
  Future<void> pay(int minor, String id) =>
      repo.addSavingsContribution(actor, jar, id,
          participantKey: 'owner:$actor',
          amountMinor: minor,
          date: date,
          note: '');
  var expected = 405.0;
  for (final minor in [2000, 2025, 1, 110, 9999]) {
    final id = 'e$minor', amount = minor / 100, before = expected;
    await pay(minor, id);
    expected -= amount;
    final w = (await wallet.get()).data()!;
    final move = (await wallet
            .collection('transactions')
            .doc('savings_${jar}_$id')
            .get())
        .data()!;
    final entry = (await wallet
            .collection('balance_entries')
            .doc(w['lastBalanceEntryId'] as String)
            .get())
        .data()!;
    final c =
        (await db.doc('shared_savings/$jar/contributions/$id').get()).data()!;
    check(
        w['balance'] == expected &&
            move['amount'] == amount &&
            entry['delta'] == expected - before &&
            c['amountMinor'] == minor &&
            entry['sourceId'] == id,
        'numeric $minor');
    print('R2 NUM $platform $actor $jar $minor ${w['lastBalanceEntryId']}');
  }
  final count = (await wallet.collection('balance_entries').get()).size;
  print('R2 STEP retry');
  await pay(2025, 'e2025');
  print('R2 PASS retry');
  bool rejected = false;
  try {
    await pay(99999999, 'poor');
  } catch (error) {
    rejected = error is InsufficientSavingsFunds ||
        (kIsWeb &&
            error
                .toString()
                .contains('Dart exception thrown from converted Future'));
    print('R2 REJECTION typed=${error is InsufficientSavingsFunds}: $error');
  }
  check(rejected, 'insufficient accepted');
  check(
      await balance(wallet) == expected &&
          (await wallet.collection('balance_entries').get()).size == count &&
          !(await wallet
                  .collection('transactions')
                  .doc('savings_${jar}_poor')
                  .get())
              .exists &&
          !(await db.doc('shared_savings/$jar/contributions/poor').get())
              .exists,
      'retry or rejection');
  final list = wallet.collection('lists').doc('l');
  await list.set({'createdByUid': actor, 'name': 'Test list', 'total': 0});
  await repo.addWalletExpense(
      list: ExpenseListRecordMapper.fromDoc(await list.get()),
      itemName: 'Item',
      unitPrice: 2.5,
      quantity: 2,
      date: date);
  expected -= 5;
  check(await balance(wallet) == expected, 'expense');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const platform = kIsWeb ? 'desktop' : 'android';
  const host = kIsWeb ? '127.0.0.1' : '10.0.2.2';
  const project = 'demo-financial-r23';
  try {
    final app = await Firebase.initializeApp(
        options: const FirebaseOptions(
            projectId: project,
            apiKey: 'demo-local-key',
            messagingSenderId: '123456789000',
            appId: kIsWeb
                ? '1:123456789000:web:abc123'
                : '1:123456789000:android:abc123'));
    final auth = FirebaseAuth.instanceFor(app: app);
    final db = FirebaseFirestore.instanceFor(app: app);
    await auth.useAuthEmulator(host, 9099);
    db.useFirestoreEmulator(host, 8180);
    for (final role in ['owner', 'linked']) {
      final actor = '${platform}_$role';
      await auth.signInWithEmailAndPassword(
          email: '$actor@example.test', password: 'demo-runtime-password');
      check(auth.currentUser?.uid == actor, 'test identity');
      final account = '${actor}_account';
      final wallet = db.doc('users/$actor/wallets/personal');
      final treasury = db.doc('accounts/$account/treasuries/t');
      Future<num> balance(DocumentReference<Map<String, dynamic>> doc) async =>
          (await doc.get(const GetOptions(source: Source.server)))
              .get('balance') as num;
      final loss = _LostResponse();
      var repo =
          AppRepository(firestore: db, auth: auth, transferIntents: loss);
      Future<void> send(bool direction, double amount, {String? id}) =>
          repo.transferTreasuryWallet(
              accountId: account,
              treasuryId: 't',
              amount: amount,
              toWallet: direction,
              operationId: id);
      late String postedId;
      if (role == 'owner' && await balance(wallet) == 89.75) {
        // Read the ID for assertions only. The retry must recover it from disk.
        postedId = (await wallet
                .collection('transactions')
                .where('transferVersion', isEqualTo: 2)
                .get())
            .docs
            .single
            .id;
      } else {
        try {
          await send(false, 10.25);
        } catch (error) {
          if (!error.toString().contains('test: response lost')) rethrow;
        }
        postedId = loss.savedId;
        if (role == 'owner') {
          check(await balance(wallet) == 89.75, 'commit before process exit');
          debugPrint('R24 RESTART REQUIRED $platform');
          return;
        }
      }
      check(await balance(wallet) == 89.75, 'first commit');
      repo = AppRepository(firestore: db, auth: auth);
      await send(false, 10.25);
      check(await balance(wallet) == 89.75 && await balance(treasury) == 110.25,
          'restart retry');
      for (final payload in [(false, 11.0), (true, 10.25)]) {
        var rejected = false;
        try {
          await send(payload.$1, payload.$2, id: postedId);
        } catch (_) {
          rejected = true;
        }
        check(rejected, 'conflict');
      }
      await send(true, 4, id: 'second');
      check(await balance(wallet) == 93.75 && await balance(treasury) == 106.25,
          'second commit');
      for (final id in [postedId, 'second']) {
        final ref = wallet.collection('transactions').doc(id);
        final doc = await ref.get();
        check(doc.get('transferVersion') == 2, 'writer version');
        final entry = WalletTransactionMapper.fromDoc(doc);
        await repo.deleteWalletTransaction(entry);
        await repo.deleteWalletTransaction(entry);
        check(
            (await db.doc('accounts/$account/operations/$id').get())
                    .get('status') ==
                'reversed',
            'receipt');
      }
      check(await balance(wallet) == 100 && await balance(treasury) == 100,
          'conservation');
      final old = WalletTransactionMapper.fromDoc(
          await wallet.collection('transactions').doc('old').get());
      await repo.deleteWalletTransaction(old);
      await repo.deleteWalletTransaction(old);
      check(await balance(wallet) == 105 && await balance(treasury) == 95,
          'historical reversal');
      await verifySavings(repo, db, actor);
      debugPrint(
          'R24 ROLE $platform $role both directions, restart, conflicts and reversals PASS');
    }
    debugPrint('R24 PASS $platform');
  } catch (error, stack) {
    debugPrint('R24 FAILURE $platform $error\n$stack');
  }
}
