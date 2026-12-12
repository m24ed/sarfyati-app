import 'package:sarfiyat_app/features/wallet/data/wallet_transaction_mapper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/wallet/data/transfer_intent_store.dart';

// Test entry point for the loopback-only Auth and Firestore emulators.
class _LostResponse implements TransferIntentStore {
  final disk = SqliteTransferIntentStore();
  late String savedId;
  @override
  Future<TransferIntent> reserve(String actor, TransferIntent proposal, {required bool explicitId}) async {
    final saved = await disk.reserve(actor,proposal,explicitId:explicitId);
    savedId = saved.id;
    return saved;
  }
  @override
  Future<void> finish(String actor,String id) async => throw StateError('test: response lost');
}

void check(bool ok,String step) {
  if (!ok) throw StateError(step);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const platform = kIsWeb ? 'desktop' : 'android';
  const host = kIsWeb ? '127.0.0.1' : '10.0.2.2';
  const project = 'demo-financial-r23';
  try {
    final app = await Firebase.initializeApp(options: const FirebaseOptions(projectId:project,
        apiKey:'demo-local-key', messagingSenderId:'123456789000',
        appId:kIsWeb ? '1:123456789000:web:abc123' : '1:123456789000:android:abc123'));
    final auth = FirebaseAuth.instanceFor(app:app);
    final db = FirebaseFirestore.instanceFor(app:app);
    await auth.useAuthEmulator(host,9099);
    db.useFirestoreEmulator(host,8180);
    for (final role in ['owner','linked']) {
      final actor = '${platform}_$role';
      await auth.signInWithEmailAndPassword(email:'$actor@example.test',password:'demo-runtime-password');
      check(auth.currentUser?.uid == actor,'test identity');
      final account = '${actor}_account';
      final wallet = db.doc('users/$actor/wallets/personal');
      final treasury = db.doc('accounts/$account/treasuries/t');
      Future<num> balance(DocumentReference<Map<String,dynamic>> doc) async =>
        (await doc.get(const GetOptions(source:Source.server))).get('balance') as num;
      final loss = _LostResponse();
      var repo = AppRepository(firestore:db,auth:auth,transferIntents:loss);
      Future<void> send(bool direction, double amount,{String? id}) =>
          repo.transferTreasuryWallet(accountId:account,treasuryId:'t',amount:amount,toWallet:direction,operationId:id);
      try { await send(false,10.25); } catch (error,stack) {
        if (!error.toString().contains('test: response lost')) {
          debugPrint('R23 initial failure $error\n$stack');
          rethrow;
        }
      }
      check(await balance(wallet)==89.75,'first commit');
      repo = AppRepository(firestore:db,auth:auth);
      await send(false,10.25);
      check(await balance(wallet)==89.75 && await balance(treasury)==110.25,'restart retry');
      for(final payload in [(false,11.0),(true,10.25)]) {
        var rejected=false;
        try { await send(payload.$1,payload.$2,id:loss.savedId); } catch (_) { rejected=true; }
        check(rejected,'conflict');
      }
      await send(true,4,id:'second');
      check(await balance(wallet)==93.75 && await balance(treasury)==106.25,'second commit');
      for (final id in [loss.savedId,'second']) {
        final ref=wallet.collection('transactions').doc(id);
        final doc=await ref.get();
        check(doc.get('transferVersion')==2,'writer version');
        final entry=WalletTransactionMapper.fromDoc(doc);
        await repo.deleteWalletTransaction(entry);
        await repo.deleteWalletTransaction(entry);
        check((await db.doc('accounts/$account/operations/$id').get()).get('status')=='reversed','receipt');
      }
      check(await balance(wallet)==100 && await balance(treasury)==100,'conservation');
      final old=WalletTransactionMapper.fromDoc(await wallet.collection('transactions').doc('old').get());
      await repo.deleteWalletTransaction(old);
      await repo.deleteWalletTransaction(old);
      check(await balance(wallet)==105 && await balance(treasury)==95,'historical reversal');
      debugPrint('R23 ROLE $platform $role both directions, restart, conflicts and reversals PASS');
    }
    debugPrint('R23 PASS $platform');
  } catch(error,stack) {
    debugPrint('R23 FAILURE $platform $error\n$stack');
  }
}
