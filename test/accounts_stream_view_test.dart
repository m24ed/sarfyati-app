import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/accounts/accounts_stream_view.dart';

class _Repository extends AppRepository {
  _Repository()
      : super(firestore: FakeFirebaseFirestore(), auth: MockFirebaseAuth());
  final streams = <String, StreamController<List<FinancialAccount>>>{};
  final scopes = <String>[];
  @override
  Stream<List<FinancialAccount>> watchAccounts(AppUserProfile profile,
      {bool archived = false}) {
    scopes.add(profile.uid);
    return streams
        .putIfAbsent(profile.uid, () => StreamController.broadcast(sync: true))
        .stream;
  }

  Future<void> close() async {
    for (final stream in streams.values) {
      await stream.close();
    }
  }
}

AppUserProfile _profile(String id) => AppUserProfile(
    uid: id,
    name: id,
    email: '$id@example.test',
    role: 'client',
    accountIds: const ['a']);
FinancialAccount _account(String id) => FinancialAccount(
    id: id,
    name: id,
    description: '',
    ownerUid: 'owner',
    archived: false,
    totalExpenses: 0,
    createdAt: DateTime(2026));

void main() {
  testWidgets('permission errors replace spinner and retry resubscribes',
      (tester) async {
    final repo = _Repository();
    addTearDown(repo.close);
    var refreshes = 0;
    await tester.pumpWidget(MaterialApp(
        home: AccountsStreamView(
            repository: repo,
            profile: _profile('client'),
            onRetry: () async {
              refreshes++;
            },
            builder: (_, accounts) => Text(accounts.first.name))));
    repo.streams['client']!.addError(FirebaseException(
        plugin: 'cloud_firestore', code: 'permission-denied'));
    await tester.pump();
    expect(find.text('تعذر تحميل الحسابات'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pump();
    expect(refreshes, 1);
    expect(repo.scopes.length, 2);
    repo.streams['client']!.add([_account('shared')]);
    await tester.pump();
    expect(find.text('shared'), findsOneWidget);
  });
  testWidgets('a silent stream times out and still recovers when data arrives',
      (tester) async {
    final repo = _Repository();
    addTearDown(repo.close);
    await tester.pumpWidget(MaterialApp(
        home: AccountsStreamView(
            repository: repo,
            profile: _profile('client'),
            builder: (_, accounts) => Text(accounts.first.name))));
    await tester.pump(const Duration(seconds: 13));
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    repo.streams['client']!.add([_account('arrived')]);
    await tester.pump();
    expect(find.text('arrived'), findsOneWidget);
  });
  testWidgets(
      'switching users clears old account data and keeps selection rebuilds stable',
      (tester) async {
    final repo = _Repository();
    addTearDown(repo.close);
    final profiles = {
      'primary': _profile('primary'),
      'secondary': _profile('secondary')
    };
    Future<void> open(String user) => tester.pumpWidget(MaterialApp(
        home: AccountsStreamView(
            repository: repo,
            profile: profiles[user]!,
            builder: (_, accounts) => Text(accounts.first.name))));
    await open('primary');
    repo.streams['primary']!.add([_account('private')]);
    await tester.pump();
    expect(find.text('private'), findsOneWidget);
    await open('primary');
    expect(repo.scopes.length, 1);
    await open('secondary');
    expect(find.text('private'), findsNothing);
    repo.streams['primary']!.add([_account('late-private')]);
    repo.streams['secondary']!.add([_account('invited')]);
    await tester.pump();
    expect(find.text('invited'), findsOneWidget);
    expect(find.text('late-private'), findsNothing);
  });
  testWidgets(
      'profile refresh retries a previously rejected invitation even with unchanged account IDs',
      (tester) async {
    final repo = _Repository();
    addTearDown(repo.close);
    Future<void> open() => tester.pumpWidget(MaterialApp(
        home: AccountsStreamView(
            repository: repo,
            profile: _profile('client'),
            builder: (_, accounts) => Text(accounts.first.name))));
    await open();
    repo.streams['client']!.addError(FirebaseException(
        plugin: 'cloud_firestore', code: 'permission-denied'));
    await tester.pump();
    await open();
    expect(repo.scopes.length, 2);
    repo.streams['client']!.add([_account('linked')]);
    await tester.pump();
    expect(find.text('linked'), findsOneWidget);
  });
}
