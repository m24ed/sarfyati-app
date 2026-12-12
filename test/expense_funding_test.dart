import 'package:sarfiyat_app/features/wallet/domain/wallet_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'support/memory_transfer_intents.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/controllers/session_controller.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/core/widgets/ui_kit.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/data/local_database_service.dart';
import 'package:sarfiyat_app/features/accounts/list_detail_page.dart';

class _MemoryCache extends LocalDatabaseService {
  @override
  Future<List<Map<String, dynamic>>> readCollection(String key) async => [];
  @override
  Future<void> replaceCollection(
      String key, List<Map<String, dynamic>> items) async {}
}

class _StaleCache extends _MemoryCache {
  @override
  Future<List<Map<String, dynamic>>> readCollection(String key) async => [
        {'_id': 'owner', 'name': 'الرئيسي', 'ownerUid': 'owner', 'balance': 0}
      ];
}

class _FundingRepository extends AppRepository {
  _FundingRepository(this.db)
      : super(
            transferIntents: MemoryTransferIntents(),
            firestore: db,
            auth: MockFirebaseAuth(
                mockUser: MockUser(uid: 'owner'), signedIn: true));
  final FakeFirebaseFirestore db;
  @override
  Stream<List<TreasuryRecord>> watchTreasuries(String accountId,
      {String? ownerUid}) {
    return Stream.fromFuture(
            db.collection('accounts/$accountId/treasuries').get())
        .map((snapshot) => snapshot.docs
            .map(TreasuryRecordMapper.fromDoc)
            .where((fund) => ownerUid == null || fund.ownerUid == ownerUid)
            .toList());
  }

  @override
  Stream<List<ClientRecord>> watchClients(String accountId,
          {String? addedByUid}) =>
      Stream.fromFuture(db.collection('accounts/$accountId/clients').get())
          .map((snapshot) => snapshot.docs.map(ClientRecord.fromDoc).toList());
}

class _SlowFundingRepository extends _FundingRepository {
  _SlowFundingRepository(super.db);

  @override
  Stream<List<TreasuryRecord>> watchTreasuries(String accountId,
          {String? ownerUid}) =>
      super
          .watchTreasuries(accountId, ownerUid: ownerUid)
          .asyncMap((items) async {
        await Future<void>.delayed(const Duration(seconds: 10));
        return items;
      });

  @override
  Stream<List<ClientRecord>> watchClients(String accountId,
          {String? addedByUid}) =>
      super
          .watchClients(accountId, addedByUid: addedByUid)
          .asyncMap((items) async {
        await Future<void>.delayed(const Duration(seconds: 10));
        return items;
      });
}

void main() {
  late FakeFirebaseFirestore db;
  late AppRepository repo;
  late FinancialAccount account;
  late ExpenseListRecord list;
  setUp(() async {
    await initializeDateFormatting('ar');
    Get.testMode = true;
    db = FakeFirebaseFirestore();
    repo = _FundingRepository(db);
    Get.put<AppRepository>(repo);
    Get.put<WalletRepository>(Get.find<AppRepository>());
    Get.put<LocalDatabaseService>(_MemoryCache());
    SharedPreferences.setMockInitialValues({});
    final session = SessionController(await SharedPreferences.getInstance());
    session.profile.value = const AppUserProfile(
        uid: 'owner',
        name: 'Owner',
        email: 'owner@test.com',
        role: 'owner',
        accountIds: ['a']);
    Get.put<SessionController>(session);
    await db
        .doc('accounts/a')
        .set({'name': 'A', 'ownerUid': 'owner', 'totalExpenses': 0});
    await db.doc('accounts/a/lists/l').set(
        {'name': 'L', 'kind': 'regular', 'createdByUid': 'owner', 'total': 0});
    await db
        .doc('accounts/a/treasuries/owner')
        .set({'name': 'الرئيسي', 'ownerUid': 'owner', 'balance': 100});
    await db
        .doc('accounts/a/treasuries/client')
        .set({'name': 'الرئيسي', 'ownerUid': 'client', 'balance': 50});
    await db.doc('accounts/a/clients/c').set({
      'name': 'أحمد',
      'uid': 'client',
      'email': 'client@test.com',
      'addedByUid': 'owner'
    });
    account = FinancialAccountMapper.fromDoc(await db.doc('accounts/a').get());
    list = ExpenseListRecordMapper.fromDoc(
        await db.doc('accounts/a/lists/l').get());
  });
  tearDown(Get.reset);

  Future<void> open(WidgetTester tester, {ExpenseRecord? expense}) async {
    tester.view.physicalSize = const Size(320, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(GetMaterialApp(
        scaffoldMessengerKey: appScaffoldMessengerKey,
        home: Scaffold(
            body: TextButton(
                onPressed: () => showExpenseDialog(
                    account: account,
                    list: list,
                    repository: repo,
                    expense: expense),
                child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
  }

  Future<void> fillAndSave(WidgetTester tester) async {
    await tester.enterText(
        find.byWidgetPredicate((w) =>
            w is TextField && w.decoration?.labelText == 'تفاصيل المنتج'),
        'شراء');
    await tester.enterText(
        find.byWidgetPredicate((w) =>
            w is TextField &&
            !w.readOnly &&
            (w.decoration?.labelText?.contains('السعر') ?? false)),
        '20');
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
  }

  Future<num> balance(String id) async =>
      (await db.doc('accounts/a/treasuries/$id').get())['balance'] as num;

  testWidgets('expense fields open immediately while funding reads are slow',
      (tester) async {
    repo = _SlowFundingRepository(db);
    Get.replace<AppRepository>(repo);
    tester.view.physicalSize = const Size(320, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(GetMaterialApp(
        scaffoldMessengerKey: appScaffoldMessengerKey,
        home: Scaffold(
            body: TextButton(
                onPressed: () => showExpenseDialog(
                    account: account, list: list, repository: repo),
                child: const Text('open')))));

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('إضافة مصروف'), findsOneWidget);
    expect(find.text('المصروف على حساب'), findsNothing);
    expect(
        find.byWidgetPredicate((widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'تفاصيل المنتج'),
        findsOneWidget);
    expect(
        find.textContaining('يمكنك إكمال تفاصيل المنتج الآن'), findsOneWidget);

    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.textContaining('يمكنك إكمال تفاصيل المنتج الآن'), findsNothing);
  });

  testWidgets(
      'regular purchase defaults to owner fund and deducts through the real dialog',
      (tester) async {
    await open(tester);
    await fillAndSave(tester);
    expect(await balance('owner'), 80);
    expect(await balance('client'), 50);
    final purchase =
        (await db.collection('accounts/a/expenses').get()).docs.single;
    expect(purchase['treasuryId'], 'owner');
    expect((await db.doc('accounts/a').get())['totalExpenses'], 20);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'owner records client purchase against client fund without charging owner twice',
      (tester) async {
    await open(tester);
    await tester
        .ensureVisible(find.byType(DropdownButtonFormField<TreasuryRecord>));
    await tester.tap(find.byType(DropdownButtonFormField<TreasuryRecord>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('أحمد').last);
    await tester.pumpAndSettle();
    await fillAndSave(tester);
    expect(await balance('owner'), 100);
    expect(await balance('client'), 30);
    expect(
        (await db.collection('accounts/a/expenses').get())
            .docs
            .single['createdByUid'],
        'owner');
  });
  Future<void> chooseClient(WidgetTester tester, String name) async {
    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سلفة العميل • $name').last);
    await tester.pumpAndSettle();
  }

  testWidgets('owner explicitly selects an assigned email client',
      (tester) async {
    await db.doc('accounts/a/lists/l').update({
      'participantClientIds': ['c']
    });
    await open(tester);
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    expect(find.text('المصروف على حساب'), findsNothing);
    expect(find.byType(DropdownButtonFormField<TreasuryRecord>), findsNothing);
    await chooseClient(tester, 'أحمد');
    await fillAndSave(tester);
    final purchase =
        (await db.collection('accounts/a/expenses').get()).docs.single;
    expect(purchase['clientId'], 'c');
    expect(purchase['treasuryId'], 'client');
    expect(await balance('owner'), 100);
    expect(await balance('client'), 30);
  });
  testWidgets('assigned virtual client consumes its advance in a private list',
      (tester) async {
    await db
        .doc('accounts/a/clients/c')
        .update({'isVirtual': true, 'uid': null, 'email': ''});
    await db.doc('accounts/a/lists/l').update({
      'participantClientIds': ['c'],
      'kind': 'private'
    });
    await db.doc('accounts/a/advances/a').set({'clientId': 'c', 'amount': 50});
    list = ExpenseListRecordMapper.fromDoc(
        await db.doc('accounts/a/lists/l').get());
    await open(tester);
    await chooseClient(tester, 'أحمد');
    await fillAndSave(tester);
    expect(await balance('owner'), 100);
    final purchase =
        (await db.collection('accounts/a/expenses').get()).docs.single;
    expect(purchase['clientId'], 'c');
    expect(purchase['treasuryId'], isNull);
    final summary = (await repo.loadAccountClientSummaries(account)).single;
    expect(summary.remainingBalance, 30);
  });
  testWidgets(
      'owner can directly spend with multiple assigned clients and explicitly choose a client next',
      (tester) async {
    await db
        .doc('accounts/a/clients/v')
        .set({'name': 'علي', 'isVirtual': true, 'email': ''});
    await db.doc('accounts/a/lists/l').update({
      'participantClientIds': ['c', 'v']
    });
    await open(tester);
    await fillAndSave(tester);
    expect(
        (await db.collection('accounts/a/expenses').get())
            .docs
            .single['clientId'],
        '');
    expect(await balance('owner'), 80);
    await open(tester);
    await chooseClient(tester, 'أحمد');
    await tester.enterText(
        find.byWidgetPredicate((w) =>
            w is TextField && w.decoration?.labelText == 'تفاصيل المنتج'),
        'شراء عميل');
    await tester.enterText(
        find.byWidgetPredicate((w) =>
            w is TextField &&
            !w.readOnly &&
            (w.decoration?.labelText?.contains('السعر') ?? false)),
        '20');
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(
        (await db.collection('accounts/a/expenses').get())
            .docs
            .where((doc) => doc['itemName'] == 'شراء عميل')
            .single['clientId'],
        'c');
    expect(await balance('owner'), 80);
    expect(await balance('client'), 30);
  });
  testWidgets(
      'legacy unlinked purchase needs explicit funding selection before charging',
      (tester) async {
    await db.doc('accounts/a/expenses/old').set({
      'itemName': 'old',
      'listId': 'l',
      'kind': 'regular',
      'total': 20,
      'quantity': 1,
      'unitPrice': 20,
      'createdByUid': 'owner',
      'settled': false
    });
    await open(tester,
        expense: ExpenseRecordMapper.fromDoc(
            await db.doc('accounts/a/expenses/old').get()));
    await fillAndSave(tester);
    expect(await balance('owner'), 100);
    expect(find.textContaining('اختر صندوقًا صالحًا'), findsOneWidget);
    expect(find.textContaining('هذه العملية القديمة'), findsOneWidget);
  });

  for (final kind in ['regular', 'private']) {
    testWidgets(
        'owner spends wallet-only treasury funding with no clients or advances in $kind list',
        (tester) async {
      await db.doc('accounts/a/clients/c').delete();
      await db.doc('accounts/a/treasuries/client').delete();
      await db.doc('accounts/a/treasuries/owner').update({'balance': 0});
      await db
          .doc('users/owner/wallets/personal')
          .set({'balance': 100, 'dataVersion': 2});
      await repo.transferTreasuryWallet(
          accountId: 'a', treasuryId: 'owner', amount: 60, toWallet: false);
      await db.doc('accounts/a/lists/l').update({'kind': kind});
      list = ExpenseListRecordMapper.fromDoc(
          await db.doc('accounts/a/lists/l').get());
      expect((await db.collection('accounts/a/advances').get()).docs, isEmpty);
      await open(tester);
      expect(find.text('مصروف مباشر لي من الصندوق'), findsNothing);
      expect(find.text('المصروف على حساب'), findsNothing);
      await fillAndSave(tester);
      expect(await balance('owner'), 40);
      expect(
          (await db.doc('users/owner/wallets/personal').get())['balance'], 40);
      expect(
          (await db.collection('accounts/a/expenses').get())
              .docs
              .single['clientId'],
          '');
      expect((await db.collection('accounts/a/clients').get()).docs, isEmpty);
    });
  }

  testWidgets(
      'a wallet transfer while the form is open is validated against the current balance',
      (tester) async {
    await db.doc('accounts/a/treasuries/owner').update({'balance': 0});
    await db
        .doc('users/owner/wallets/personal')
        .set({'balance': 100, 'dataVersion': 2});
    await open(tester);
    await repo.transferTreasuryWallet(
        accountId: 'a', treasuryId: 'owner', amount: 60, toWallet: false);
    await fillAndSave(tester);
    expect(await balance('owner'), 40);
    expect((await db.collection('accounts/a/expenses').get()).docs.length, 1);
  });

  testWidgets(
      'owner defaults to direct spending even with a single assigned unfunded client',
      (tester) async {
    await db.doc('accounts/a/treasuries/client').update({'balance': 0});
    await db.doc('accounts/a/lists/l').update({
      'participantClientIds': ['c']
    });
    await open(tester);
    await fillAndSave(tester);
    expect(await balance('owner'), 80);
    expect(await balance('client'), 0);
    expect(
        (await db.collection('accounts/a/expenses').get())
            .docs
            .single['clientId'],
        '');
  });

  testWidgets('stale SQLite treasury cache cannot block a funded purchase',
      (tester) async {
    Get.replace<LocalDatabaseService>(_StaleCache());
    await open(tester);
    await fillAndSave(tester);
    expect(await balance('owner'), 80);
  });

  testWidgets('purchase records the updated treasury balance below zero',
      (tester) async {
    await open(tester);
    await db.doc('accounts/a/treasuries/owner').update({'balance': 5});
    await fillAndSave(tester);
    expect(await balance('owner'), -15);
    expect(
        (await db.collection('accounts/a/expenses').get()).docs, hasLength(1));
  });
}
