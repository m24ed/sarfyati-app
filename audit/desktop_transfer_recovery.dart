import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/wallet/data/transfer_intent_store.dart';
import 'package:sarfiyat_app/features/wallet/data/wallet_transaction_mapper.dart';

class Interrupted extends StateError {
  Interrupted() : super('simulated process exit');
}

class ObservedStore implements TransferIntentStore {
  final inner = SqliteTransferIntentStore();
  final String stage;
  String? selected;
  ObservedStore(this.stage);
  @override
  Future<TransferIntent> reserve(String actor, TransferIntent proposal,
      {required bool explicitId}) async {
    final saved = await inner.reserve(actor, proposal, explicitId: explicitId);
    selected = saved.id;
    debugPrint(
        'RESERVE uid=$actor proposed=${proposal.id} persisted=${saved.id} account=${saved.account} treasury=${saved.treasury} direction=${saved.direction} amount=${saved.amount}');
    if (stage == 'before') throw Interrupted();
    return saved;
  }

  @override
  Future<void> finish(String actor, String id) async {
    if (stage == 'post') throw Interrupted();
    await inner.finish(actor, id);
  }
}

void check(bool ok, String label) {
  if (!ok) throw StateError(label);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final params = Uri.base.queryParameters,
        actor = 'desktop_${params['run']}',
        stage = params['stage']!;
    final app = await Firebase.initializeApp(
        options: const FirebaseOptions(
            projectId: 'demo-financial-r23',
            apiKey: 'demo-local-key',
            messagingSenderId: '123456789000',
            appId: '1:123456789000:web:abc123'));
    final auth = FirebaseAuth.instanceFor(app: app),
        db = FirebaseFirestore.instanceFor(app: app);
    await auth.useAuthEmulator('127.0.0.1', 9099);
    db.useFirestoreEmulator('127.0.0.1', 8180);
    final restored = await auth.authStateChanges().first;
    debugPrint('AUTH restored=${restored?.uid} stage=$stage');
    if (stage == 'retry' && params['auth'] == 'clear') await auth.signOut();
    if (auth.currentUser == null)
      await auth.signInWithEmailAndPassword(
          email: '$actor@example.test', password: 'demo-runtime-password');
    check(auth.currentUser!.uid == actor, 'uid mismatch');
    final store = ObservedStore(stage),
        repo = AppRepository(firestore: db, auth: auth, transferIntents: store);
    final account = '${actor}_account',
        wallet = db.doc('users/$actor/wallets/personal'),
        treasury = db.doc('accounts/$account/treasuries/t');
    final ops = db.collection('accounts/$account/operations');
    Future<void> send(
            {double amount = 10.25,
            bool direction = false,
            String? a,
            String t = 't'}) =>
        repo.transferTreasuryWallet(
            accountId: a ?? account,
            treasuryId: t,
            amount: amount,
            toWallet: direction);
    Future<void> verify(double w, double t, String? status) async {
      const server = GetOptions(source: Source.server);
      check(
          (await wallet.get(server)).get('balance') == w &&
              (await treasury.get(server)).get('balance') == t,
          'balances');
      final all = (await ops.get(server))
          .docs
          .where((d) => d.data()['transferVersion'] == 2)
          .toList();
      check(
          status == null
              ? all.isEmpty
              : all.length == 1 && all.single['status'] == status,
          'receipt count/status');
      final ledger =
          (await wallet.collection('balance_entries').get(server)).size;
      check(
          ledger ==
              (status == null
                  ? 0
                  : status == 'posted'
                      ? 1
                      : 2),
          'ledger count');
      debugPrint(
          'CONFIRMED wallet=$w treasury=$t receipts=${all.length} id=${all.firstOrNull?.id} ledger=$ledger status=$status');
    }

    if (stage == 'post' || stage == 'before') {
      try {
        await send();
        throw StateError('expected interruption');
      } on Interrupted {}
      await verify(stage == 'post' ? 89.75 : 100,
          stage == 'post' ? 110.25 : 100, stage == 'post' ? 'posted' : null);
    } else if (stage == 'retry') {
      for (final fn in [
        () => send(amount: 11),
        () => send(direction: true),
        () => send(a: 'other'),
        () => send(t: 'other')
      ]) {
        try {
          await fn();
          throw StateError('expected conflict');
        } on TransferConflict {}
      }
      await send();
      await verify(89.75, 110.25, 'posted');
    } else {
      final op =
          (await ops.where('transferVersion', isEqualTo: 2).get()).docs.single;
      final id = op.id, ref = wallet.collection('transactions').doc(id);
      final record = WalletTransactionMapper.fromMap(id, {
        'type': 'transfer_to_treasury',
        'transferVersion': 2,
        'amount': 10.25,
        'accountId': account,
        'treasuryId': 't',
        'relatedOperationId': id
      });
      if (stage == 'reverse')
        check((await ref.get()).exists, 'original transfer missing');
      await repo.deleteWalletTransaction(record);
      await verify(100, 100, 'reversed');
    }
    debugPrint('CLOSURE PASS $actor $stage');
  } catch (e, st) {
    debugPrint('CLOSURE FAIL $e\n$st');
  }
}
