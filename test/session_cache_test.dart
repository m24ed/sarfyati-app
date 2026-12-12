import 'dart:async';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/data/local_database_service.dart';

class MemoryCache extends LocalDatabaseService {
  final records = <String, List<Map<String, dynamic>>>{};
  final keys = <String>[];
  Completer<void>? pendingRead;
  @override
  Future<List<Map<String, dynamic>>> readCollection(String key) async {
    keys.add(key);
    if (pendingRead != null) await pendingRead!.future;
    return records[key] ?? [];
  }

  @override
  Future<void> replaceCollection(
      String key, List<Map<String, dynamic>> items) async {
    records[key] = items;
  }
}

void main() {
  tearDown(Get.reset);

  test('old transfers stay visible when reversed receipts fill the first page',() async {
    final cache=MemoryCache();
    Get.put<LocalDatabaseService>(cache);
    final db=FakeFirebaseFirestore();
    final repo=AppRepository(firestore:db,auth:MockFirebaseAuth(mockUser:MockUser(uid:'alice'),signedIn:true));
    final receipts=db.collection('accounts/a/operations');
    for (var i=0;i<31;i++) {
      await receipts.doc('a$i').set({'type':'transfer','amount':2,'transferVersion':2,'status':'reversed'});
    }
    await receipts.doc('zLegacy').set({'type':'transfer','amount':5});
    await receipts.doc('zPosted').set({'type':'transfer','amount':4,'transferVersion':2,'status':'posted'});
    expect((await repo.watchRecentOperations('a').first).map((e)=>e.id),unorderedEquals(['zLegacy','zPosted']));
  });

  test('shared account caches are namespaced by authenticated user', () async {
    final cache = MemoryCache();
    Get.put<LocalDatabaseService>(cache);
    for (final id in ['alice', 'bob']) {
      final repo = AppRepository(
          auth: MockFirebaseAuth(mockUser: MockUser(uid: id), signedIn: true),
          firestore: FakeFirebaseFirestore());
      await repo.watchTreasuries('same-account').first;
    }
    expect(cache.keys, [
      '"alice":treasuries:same-account:all',
      '"bob":treasuries:same-account:all'
    ]);
  });

  test('a pending cache read cannot emit after sign out', () async {
    final cache = MemoryCache()..pendingRead = Completer<void>();
    cache.records['"alice":treasuries:a:all'] = [
      {'_id': 'secret', 'name': 'Private', 'ownerUid': 'alice', 'balance': 999}
    ];
    Get.put<LocalDatabaseService>(cache);
    final auth =
        MockFirebaseAuth(mockUser: MockUser(uid: 'alice'), signedIn: true);
    final repo = AppRepository(auth: auth, firestore: FakeFirebaseFirestore());
    final result = repo.watchTreasuries('a').toList();
    await Future<void>.delayed(Duration.zero);
    await auth.signOut();
    cache.pendingRead!.complete();
    expect(await result, isEmpty);
  });
}
