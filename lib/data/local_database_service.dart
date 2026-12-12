import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Cache محلي سريع للبيانات المعروضة بكثرة.
///
/// Firestore يبقى مصدر الحقيقة، بينما تعرض الواجهات نسخة SQLite أولًا ثم
/// تستبدلها بالنسخة السحابية عند وصولها. طابور Firestore الدائم مسؤول عن
/// مزامنة الكتابات التي تمت دون اتصال.
class LocalDatabaseService extends GetxService {
  late final Database _database;

  Future<void> init() async {
    final factory = kIsWeb ? databaseFactoryFfiWeb : databaseFactory;
    final root = kIsWeb ? '' : await factory.getDatabasesPath();
    _database = await factory.openDatabase(
      p.join(root, 'sarfiyati_cache_v2.db'),
      options: OpenDatabaseOptions(
          version: 1,
          onCreate: (database, _) async {
            await database.execute('''
          CREATE TABLE collection_cache (
            cache_key TEXT NOT NULL,
            item_id TEXT NOT NULL,
            payload TEXT NOT NULL,
            updated_at INTEGER NOT NULL,
            PRIMARY KEY (cache_key, item_id)
          )
        ''');
            await database.execute('''
          CREATE INDEX cache_key_index
          ON collection_cache (cache_key, updated_at DESC)
        ''');
          }),
    );
  }

  Future<List<Map<String, dynamic>>> readCollection(String key) async {
    final rows = await _database.query(
      'collection_cache',
      columns: ['item_id', 'payload'],
      where: 'cache_key = ?',
      whereArgs: [key],
      orderBy: 'updated_at DESC',
    );
    return rows.map((row) {
      final payload = _decode(row['payload']! as String);
      return <String, dynamic>{
        '_id': row['item_id']! as String,
        ...payload,
      };
    }).toList();
  }

  Future<void> replaceCollection(
    String key,
    List<Map<String, dynamic>> items,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _database.transaction((transaction) async {
      await transaction.delete(
        'collection_cache',
        where: 'cache_key = ?',
        whereArgs: [key],
      );
      final batch = transaction.batch();
      for (final item in items) {
        final copy = Map<String, dynamic>.from(item);
        final id = copy.remove('_id') as String;
        batch.insert(
          'collection_cache',
          {
            'cache_key': key,
            'item_id': id,
            'payload': jsonEncode(_encode(copy)),
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> upsertItem(
    String key,
    String id,
    Map<String, dynamic> value,
  ) async {
    await _database.insert(
      'collection_cache',
      {
        'cache_key': key,
        'item_id': id,
        'payload': jsonEncode(_encode(value)),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Object? _encode(Object? value) {
    if (value is Timestamp) {
      return {'__timestamp': value.millisecondsSinceEpoch};
    }
    if (value is DateTime) {
      return {'__timestamp': value.millisecondsSinceEpoch};
    }
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), _encode(item)));
    }
    if (value is Iterable) return value.map(_encode).toList();
    return value;
  }

  Map<String, dynamic> _decode(String payload) {
    final value = jsonDecode(payload);
    return Map<String, dynamic>.from(_decodeValue(value) as Map);
  }

  Object? _decodeValue(Object? value) {
    if (value is Map) {
      if (value.length == 1 && value.containsKey('__timestamp')) {
        return DateTime.fromMillisecondsSinceEpoch(value['__timestamp'] as int);
      }
      return value.map(
        (key, item) => MapEntry(key.toString(), _decodeValue(item)),
      );
    }
    if (value is List) return value.map(_decodeValue).toList();
    return value;
  }
}
