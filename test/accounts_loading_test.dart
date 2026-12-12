import 'dart:async';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/data/local_database_service.dart';

class _Cache extends LocalDatabaseService {
  final pendingWrite = Completer<void>();
  @override
  Future<List<Map<String, dynamic>>> readCollection(String key) async => [];
  @override
  Future<void> replaceCollection(
          String key, List<Map<String, dynamic>> items) =>
      pendingWrite.future;
}

void main() {
  tearDown(Get.reset);
  test(
      'accounts appear before cache maintenance finishes, including IDs beyond 30',
      () async {
    final cache = _Cache();
    Get.put<LocalDatabaseService>(cache);
    final db = FakeFirebaseFirestore();
    final ids = List.generate(32, (i) => 'account$i');
    for (final id in ids) {
      await db
          .doc('accounts/$id')
          .set({'name': id, 'ownerUid': 'owner', 'createdAt': DateTime(2026)});
    }
    final repo = AppRepository(
        firestore: db,
        auth: MockFirebaseAuth(
            mockUser: MockUser(uid: 'client'), signedIn: true));
    final profile = AppUserProfile(
        uid: 'client',
        name: 'Client',
        email: 'client@example.test',
        role: 'client',
        accountIds: [...ids, 'deleted']);
    final records = await repo
        .watchAccounts(profile)
        .firstWhere((items) => items.length == 32)
        .timeout(const Duration(seconds: 5));
    expect(records.map((a) => a.id), contains('account31'));
    expect(cache.pendingWrite.isCompleted, isFalse);
    cache.pendingWrite.complete();
  });
  test('a profile belonging to the previous user cannot start an account read',
      () async {
    final repo = AppRepository(
        firestore: FakeFirebaseFirestore(),
        auth: MockFirebaseAuth(
            mockUser: MockUser(uid: 'secondary'), signedIn: true));
    const old = AppUserProfile(
        uid: 'primary',
        name: 'Primary',
        email: '',
        role: 'owner',
        accountIds: ['private']);
    expect(await repo.watchAccounts(old).toList(), isEmpty);
  });
}
