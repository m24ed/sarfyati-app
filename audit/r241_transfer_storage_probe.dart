import 'package:flutter/widgets.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:sarfiyat_app/features/wallet/data/transfer_intent_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    const name = 'sarfiyati_transfer_intents.db';
    final store = SqliteTransferIntentStore();
    final stage = Uri.base.queryParameters['stage'];
    final actor = Uri.base.queryParameters['actor']!;
    final original = 'fixture-$actor';
    final id = stage == 'reserve' ? original : 'proposal';
    Future<void> snapshot(String phase) async {
      final db = await databaseFactoryFfiWeb.openDatabase(name);
      final table = await db
          .rawQuery("SELECT name FROM sqlite_master WHERE name='pending'");
      final rows = table.isEmpty
          ? []
          : await db.query('pending', where: 'actor = ?', whereArgs: [actor]);
      final pages =
          (await db.rawQuery('PRAGMA page_count')).first.values.single as int;
      final size =
          (await db.rawQuery('PRAGMA page_size')).first.values.single as int;
      print('STORE $phase path=${db.path} size=${pages * size} rows=$rows');
      if (rows.length != 1 || rows.single['id'] != original) {
        throw StateError('Pending identity is missing or changed');
      }
    }

    if (stage != 'reserve') await snapshot('before restore');
    final saved = await store.reserve(
        actor, TransferIntent(id, 'fixture', 'storage', 10.25, false),
        explicitId: false);
    await snapshot('reserved');
    print('STORE selected=${saved.id} stage=$stage');
    if (saved.id != original) throw StateError('stored identity unavailable');
    if (stage == 'recover') {
      for (final changed in [
        TransferIntent(id, 'other', 'storage', 10.25, false),
        TransferIntent(id, 'fixture', 'other', 10.25, false),
        TransferIntent(id, 'fixture', 'storage', 11, false),
        TransferIntent(id, 'fixture', 'storage', 10.25, true),
      ]) {
        try {
          await store.reserve(actor, changed, explicitId: false);
          throw StateError('Changed request accepted');
        } on TransferConflict {
          continue;
        }
      }
      await snapshot('after four conflicts');
    }
    print('STORE PASS');
  } catch (e) {
    print('STORE FAIL $e');
  }
}
