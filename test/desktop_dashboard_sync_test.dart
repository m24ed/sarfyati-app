import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/data/local_database_service.dart';
import 'package:sarfiyat_app/features/desktop_dashboard/dashboard_feed.dart';
import 'session_cache_test.dart' show MemoryCache;

void main() {
  tearDown(Get.reset);
  test('dashboard loads every account when profile documents arrive together',
      () async {
    final db = FakeFirebaseFirestore();
    final auth =
        MockFirebaseAuth(mockUser: MockUser(uid: 'alice'), signedIn: true);
    final repository = AppRepository(firestore: db, auth: auth);
    Get.put<LocalDatabaseService>(MemoryCache());
    const ids = ['project', 'travel', 'office', 'archive'];
    for (final (index, id) in ids.indexed) {
      await db.doc('accounts/$id').set({
        'name': id,
        'ownerUid': 'alice',
        'ownerName': 'Alice',
        'archived': id == 'archive',
      });
      await db.doc('accounts/$id/treasuries/main').set({
        'ownerUid': 'alice',
        'balance': (index + 1) * 100,
      });
    }
    await db
        .doc('users/alice/wallets/personal')
        .set({'balance': 0, 'dataVersion': 2});
    const profile = AppUserProfile(
        uid: 'alice', email: '', role: 'owner', name: 'Alice', accountIds: ids);
    final feed = DashboardFeed(repository)
        .watch(profile)
        .asBroadcastStream(onCancel: (subscription) => subscription.cancel());
    addTearDown(feed.listen((_) {}).cancel);

    final first = await feed
        .firstWhere((snapshot) => snapshot?.accounts.length == ids.length)
        .timeout(const Duration(seconds: 5));
    expect(
        first!.accounts.map((group) => group.account.id), unorderedEquals(ids));
    expect({for (final group in first.accounts) group.account.id: group.fund},
        {'project': 100, 'travel': 200, 'office': 300, 'archive': 400});
    expect(first.accounts.singleWhere((group) => group.account.archived).fund,
        400);

    final updated = feed
        .firstWhere((snapshot) =>
            snapshot?.accounts.any(
              (group) => group.account.id == 'travel' && group.fund == 350,
            ) ==
            true)
        .timeout(const Duration(seconds: 5));
    await db.doc('accounts/travel/treasuries/main').update({'balance': 350});
    expect((await updated)!.accounts.length, ids.length);
  });

  test('dashboard sees complete member history and writes in either client',
      () async {
    final db = FakeFirebaseFirestore();
    final auth =
        MockFirebaseAuth(mockUser: MockUser(uid: 'alice'), signedIn: true);
    final phone = AppRepository(firestore: db, auth: auth);
    final desktop = AppRepository(firestore: db, auth: auth);
    Get.put<LocalDatabaseService>(MemoryCache());
    await db.doc('accounts/a').set({'ownerUid': 'owner', 'name': 'مشروع'});
    await db
        .doc('users/alice/wallets/personal')
        .set({'balance': 0, 'dataVersion': 2});
    for (var i = 0; i < 36; i++) {
      await db.doc('accounts/a/operations/op$i').set({
        'createdByUid': 'alice',
        'type': 'debit',
        'amount': 1,
        'title': 'شراء $i'
      });
    }
    await db
        .doc('accounts/a/operations/private')
        .set({'createdByUid': 'bob', 'type': 'debit', 'amount': 999});
    await db.doc('accounts/a/operations/reversed').set({
      'createdByUid': 'alice',
      'type': 'transfer',
      'transferVersion': 2,
      'status': 'reversed',
      'amount': 20
    });
    const profile = AppUserProfile(
        uid: 'alice',
        email: '',
        role: 'client',
        name: 'Alice',
        accountIds: ['a']);
    final feed = DashboardFeed(desktop)
        .watch(profile)
        .asBroadcastStream(onCancel: (subscription) => subscription.cancel());
    final keepListening = feed.listen((_) {});
    addTearDown(keepListening.cancel);
    final first = await feed.firstWhere((s) => s != null);
    expect(first!.entries.length, 36);
    final updated = feed
        .firstWhere((s) => s?.walletBalance == 15 && s!.entries.length == 37);
    await phone.addWalletMoney(
        amount: 15, source: 'من الهاتف', date: DateTime.now());
    expect(
        (await updated.timeout(const Duration(seconds: 5),
                onTimeout: () => throw StateError('updated')))!
            .entries
            .any((e) => e.source == 'من الهاتف'),
        isTrue);
    final reflected = phone
        .watchWalletTransactions()
        .firstWhere((rows) => rows.any((r) => r.source == 'من الحاسبة'));
    await desktop.addWalletMoney(
        amount: 10, source: 'من الحاسبة', date: DateTime.now());
    expect((await reflected).length, 2);
    final renamed = feed.firstWhere(
        (s) => s != null && s.entries.any((e) => e.title == 'شراء محدث'));
    await db.doc('accounts/a/operations/op35').update({'title': 'شراء محدث'});
    expect(
        (await renamed.timeout(const Duration(seconds: 5),
                onTimeout: () => throw StateError('renamed')))!
            .entries
            .length,
        38);
    final removed = feed.firstWhere((s) =>
        s != null &&
        s.entries.length == 37 &&
        !s.entries.any((e) => e.title == 'شراء محدث'));
    await db.doc('accounts/a/operations/op35').delete();
    expect(
        (await removed.timeout(const Duration(seconds: 5),
                onTimeout: () => throw StateError('removed')))!
            .walletBalance,
        25);
    final metadata = feed
        .firstWhere((s) => s?.accounts.single.account.summaryClosed == true);
    await db.doc('accounts/a').update({'summaryClosed': true});
    expect(
        (await metadata.timeout(const Duration(seconds: 5),
                onTimeout: () => throw StateError('metadata')))!
            .entries
            .length,
        37);
    final ownerView = feed
        .firstWhere((s) => s != null && s.entries.any((e) => e.amount == 999));
    await db.doc('accounts/a').update({'ownerUid': 'alice'});
    await ownerView.timeout(const Duration(seconds: 5),
        onTimeout: () => throw StateError('ownerView'));
    final memberView = feed.firstWhere(
        (s) => s != null && s.accounts.single.account.ownerUid == 'owner');
    await db.doc('accounts/a').update({'ownerUid': 'owner'});
    expect(
        (await memberView.timeout(const Duration(seconds: 5),
                onTimeout: () => throw StateError('memberView')))!
            .entries
            .any((e) => e.amount == 999),
        isFalse);
  });
}
