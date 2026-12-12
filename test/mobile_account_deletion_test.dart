import 'dart:async';
import 'dart:convert';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/data/local_database_service.dart';
import 'session_cache_test.dart' show MemoryCache;

void main() {
  const profile = AppUserProfile(
      uid: 'owner', name: '', email: '', role: 'owner', accountIds: ['a', 'b']);
  late AppRepository repo;
  late FakeFirebaseFirestore db;
  setUp(() async {
    Get.put<LocalDatabaseService>(MemoryCache());
    db = FakeFirebaseFirestore();
    repo = Get.put(AppRepository(
        firestore: db,
        auth: MockFirebaseAuth(
            mockUser: MockUser(uid: 'owner'), signedIn: true)));
    for (final id in ['a', 'b']) {
      await db
          .doc('accounts/$id')
          .set({'ownerUid': 'owner', 'name': id, 'createdAt': DateTime(2026)});
    }
  });
  tearDown(Get.reset);
  test(
      'pending job removes only accepted account, with no status polling or local document deletion',
      () async {
    final seen = <String>[];
    final stream = repo.watchAccounts(profile);
    final initial = Completer<void>();
    final removed = Completer<void>();
    final sub = stream.listen((items) {
      if (items.length == 2 && !initial.isCompleted) initial.complete();
      if (initial.isCompleted &&
          items.length == 1 &&
          items.single.id == 'b' &&
          !removed.isCompleted) {
        removed.complete();
      }
    });
    addTearDown(sub.cancel);
    await initial.future.timeout(const Duration(seconds: 3));
    final done = await http
        .runWithClient(
            () => repo.deleteAccount('a'),
            () => MockClient((request) async {
                  seen.add(jsonDecode(request.body)['action'] as String);
                  return http.Response('{"status":"pending"}', 200);
                }))
        .timeout(const Duration(seconds: 1));
    expect(done, isFalse);
    await removed.future.timeout(const Duration(seconds: 2));
    expect(seen, ['delete']);
    expect((await db.doc('accounts/a').get()).exists, isTrue);
    expect(
        (await repo.watchAccounts(profile).first).any((item) => item.id == 'a'),
        isFalse);
  });
  test('duplicate archived requests share one submission and expose progress',
      () async {
    await db.doc('accounts/a').update({'archived': true});
    final archived = repo.watchAccounts(profile, archived: true);
    final ready = Completer<void>();
    final hidden = Completer<void>();
    final subscription = archived.listen((items) {
      if (items.isNotEmpty && !ready.isCompleted) ready.complete();
      if (ready.isCompleted && items.isEmpty && !hidden.isCompleted) {
        hidden.complete();
      }
    });
    addTearDown(subscription.cancel);
    await ready.future.timeout(const Duration(seconds: 3));
    var calls = 0;
    final response = Completer<http.Response>();
    final started = Completer<void>();
    final requests = http.runWithClient(
        () => Future.wait([repo.deleteAccount('a'), repo.deleteAccount('a')]),
        () => MockClient((_) async {
              calls++;
              if (!started.isCompleted) started.complete();
              return response.future;
            }));
    await started.future.timeout(const Duration(seconds: 3));
    expect(repo.sendingDeletions.value, contains((uid: 'owner', id: 'a')));
    expect(hidden.isCompleted, isFalse);
    response.complete(http.Response('{"status":"running"}', 200));
    expect(await requests, [false, false]);
    expect(calls, 1);
    expect(repo.sendingDeletions.value, isEmpty);
    await hidden.future.timeout(const Duration(seconds: 3));
  });
  test('rejected request leaves the account available and supports retry',
      () async {
    Future<bool> request(int code) => http.runWithClient(
        () => repo.deleteAccount('a'),
        () => MockClient(
            (_) async => http.Response('{"status":"complete"}', code)));
    await expectLater(request(403), throwsFormatException);
    expect(
        (await repo
                .watchAccounts(profile)
                .firstWhere((items) => items.length == 2))
            .length,
        2);
    expect(await request(200), isTrue);
  });
}
