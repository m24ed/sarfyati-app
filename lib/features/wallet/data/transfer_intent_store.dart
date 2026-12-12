import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'transfer_journal_native.dart'
    if (dart.library.js_interop) 'transfer_journal_web.dart' as journal;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

class TransferConflict extends StateError {
  TransferConflict() : super('توجد محاولة تحويل بنفس المعرّف وبيانات مختلفة');
}

class LegacyTransferNotSafelyReversible extends StateError {
  LegacyTransferNotSafelyReversible()
      : super('تعذر التحقق من مراجع التحويل السابق لعكسه بأمان');
}

class TransferIntent {
  const TransferIntent(
      this.id, this.account, this.treasury, this.amount, this.toWallet);
  final String id, account, treasury;
  final double amount;
  final bool toWallet;
  String get direction =>
      toWallet ? 'transfer_from_treasury' : 'transfer_to_treasury';

  bool matches(TransferIntent other) =>
      account == other.account &&
      treasury == other.treasury &&
      amount == other.amount &&
      toWallet == other.toWallet;
}

abstract interface class TransferIntentStore {
  Future<TransferIntent> reserve(String actor, TransferIntent proposal,
      {required bool explicitId});
  Future<void> finish(String actor, String id);
}

/// One unresolved request per signed-in user. SQLite serializes concurrent
/// reservations and commits the identity before Firestore is contacted.
class SqliteTransferIntentStore implements TransferIntentStore {
  late final Future<Database> _database = _open();
  Future<Database> _open() async {
    final factory = kIsWeb ? databaseFactoryFfiWeb : databaseFactory;
    final root = kIsWeb ? '' : await factory.getDatabasesPath();
    return factory.openDatabase(p.join(root, 'sarfiyati_transfer_intents.db'),
        options: OpenDatabaseOptions(
            version: 1,
            onCreate: (db, _) async {
              await db.execute(
                  'CREATE TABLE pending (actor TEXT PRIMARY KEY, id TEXT NOT NULL, '
                  'account TEXT NOT NULL, treasury TEXT NOT NULL, amount REAL NOT NULL, toWallet INTEGER NOT NULL)');
            }));
  }

  @override
  Future<TransferIntent> reserve(String actor, TransferIntent proposal,
      {required bool explicitId}) async {
    final candidate = await (await _database).transaction((tx) async {
      final rows =
          await tx.query('pending', where: 'actor = ?', whereArgs: [actor]);
      if (rows.isNotEmpty) {
        final row = rows.single;
        final saved = TransferIntent(
            row['id'] as String,
            row['account'] as String,
            row['treasury'] as String,
            (row['amount'] as num).toDouble(),
            row['toWallet'] == 1);
        if (!kIsWeb &&
            (!saved.matches(proposal) ||
                (explicitId && saved.id != proposal.id))) {
          throw TransferConflict();
        }
        return saved;
      }
      if (!kIsWeb) {
        await tx.insert('pending', {
          'actor': actor,
          'id': proposal.id,
          'account': proposal.account,
          'treasury': proposal.treasury,
          'amount': proposal.amount,
          'toWallet': proposal.toWallet ? 1 : 0
        });
      }
      return proposal;
    });
    if (!kIsWeb) return candidate;
    // Import an unresolved pre-upgrade SQLite row under its original ID.
    Map<String, Object> encode(TransferIntent item) => {
          'id': item.id,
          'account': item.account,
          'treasury': item.treasury,
          'amount': item.amount,
          'toWallet': item.toWallet,
        };
    final encoded = await journal.reserve(
        actor,
        jsonEncode({
          'proposal': encode(proposal),
          'legacy': identical(candidate, proposal) ? null : encode(candidate),
        }));
    final row = jsonDecode(encoded) as Map<String, dynamic>;
    final saved = TransferIntent(
        row['id'] as String,
        row['account'] as String,
        row['treasury'] as String,
        (row['amount'] as num).toDouble(),
        row['toWallet'] as bool);
    if (!saved.matches(proposal) || (explicitId && saved.id != proposal.id)) {
      throw TransferConflict();
    }
    return saved;
  }

  @override
  Future<void> finish(String actor, String id) async {
    await (await _database).delete('pending',
        where: 'actor = ? AND id = ?', whereArgs: [actor, id]);
    if (kIsWeb) await journal.finish(actor, id);
  }
}
