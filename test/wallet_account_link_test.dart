import 'package:sarfiyat_app/features/reports/expense_summary_page.dart';
import 'package:sarfiyat_app/features/wallet/domain/wallet_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sarfiyat_app/core/controllers/session_controller.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/wallet/wallet_page.dart';
import 'package:sarfiyat_app/features/treasury/treasury_page.dart';
import 'package:sarfiyat_app/features/treasury/treasury_action_dock.dart';

class _Repository extends AppRepository {
  _Repository(this.db)
      : super(
            firestore: db,
            auth: MockFirebaseAuth(
                mockUser: MockUser(uid: 'alice'), signedIn: true));
  final FakeFirebaseFirestore db;

  @override
  Stream<List<FinancialAccount>> watchAccounts(AppUserProfile profile,
          {bool archived = false}) =>
      db.collection('accounts').snapshots().map((snapshot) => snapshot.docs
          .map(FinancialAccountMapper.fromDoc)
          .where((account) => account.archived == archived)
          .toList());

  @override
  Stream<List<TreasuryRecord>> watchTreasuries(String accountId,
          {String? ownerUid}) =>
      db
          .collection('accounts/$accountId/treasuries')
          .where('ownerUid', isEqualTo: ownerUid)
          .snapshots()
          .map((snapshot) =>
              snapshot.docs.map(TreasuryRecordMapper.fromDoc).toList());

  @override
  Stream<double> watchWalletBalance() => Stream.value(100);

  @override
  Stream<List<MoneyOperation>> watchTreasuryIncoming(String accountId) =>
      Stream.value([
        MoneyOperation(
            id: 'income',
            title: 'وارد',
            date: DateTime(2026),
            amount: 500,
            type: 'credit',
            source: 'مستلم')
      ]);
  @override
  Stream<List<MoneyOperation>> watchReceivedAdvances(String accountId) =>
      Stream.value([]);
  @override
  Stream<List<MoneyOperation>> watchAdvances(String accountId,
          {String? clientId, String? clientUid, String? createdByUid}) =>
      Stream.value([]);
  @override
  Stream<List<ExpenseListRecord>> watchLists(
          String accountId, AppUserProfile profile,
          {required ListKind kind, bool isAccountOwner = false}) =>
      Stream.value([
        ExpenseListRecord(
            id: 'list',
            name: 'قائمة',
            kind: kind,
            createdByUid: 'alice',
            total: accountId == expensiveAccount ? 1350 : 100,
            createdAt: DateTime(2026))
      ]);
  String? expensiveAccount;
  @override
  Stream<List<ClientAccountSummary>> watchAccountClientSummaries(
          FinancialAccount account) =>
      Stream.value([]);
}

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  tearDown(() => Get.reset());

  testWidgets('new accounts enable transfer and selection changes destination',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final db = FakeFirebaseFirestore();
    final repo = Get.put<AppRepository>(_Repository(db));
    Get.put<WalletRepository>(Get.find<AppRepository>());
    final session =
        Get.put(SessionController(await SharedPreferences.getInstance()));
    session.profile.value = const AppUserProfile(
        uid: 'alice', name: 'Alice', email: '', role: 'owner', accountIds: []);
    await tester.pumpWidget(const GetMaterialApp(home: HomeWalletPage()));
    await tester.pumpAndSettle();
    final action = find
        .ancestor(of: find.text('ترحيل'), matching: find.byType(InkWell))
        .first;
    expect(tester.widget<InkWell>(action).onTap != null, isFalse);

    final firstId =
        await repo.createAccount('الحساب الأول', '', ownerName: 'Alice');
    await tester.pumpAndSettle();
    expect(tester.widget<InkWell>(action).onTap != null, isTrue);
    expect(find.text('الحساب الأول'), findsNothing);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.text('الصندوق الرئيسي - الحساب الأول'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();

    final secondId =
        await repo.createAccount('الحساب الثاني', '', ownerName: 'Alice');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wallet-active-account')));
    await tester.pumpAndSettle();
    await tester.tap(find.ancestor(
        of: find.text('الحساب الثاني').last,
        matching: find.byType(CheckedPopupMenuItem<FinancialAccount>)));
    await tester.pumpAndSettle();
    expect(session.activeAccountId, secondId);
    expect(session.expenseSummaryAccountId, secondId);
    expect(tester.widget<WalletPage>(find.byType(WalletPage)).account?.id,
        secondId);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.text('الصندوق الرئيسي - الحساب الثاني'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();

    await repo.archiveAccount(secondId, true);
    await tester.pumpAndSettle();
    expect(tester.widget<WalletPage>(find.byType(WalletPage)).account?.id,
        firstId);
    await repo.archiveAccount(firstId, true);
    await tester.pumpAndSettle();
    expect(tester.widget<InkWell>(action).onTap != null, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'embedded summary switches the fund and wallet to the chosen account',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final db = FakeFirebaseFirestore();
    final repo = Get.put<AppRepository>(_Repository(db));
    Get.put<WalletRepository>(Get.find<AppRepository>());
    final preferences = await SharedPreferences.getInstance();
    final session = Get.put(SessionController(preferences));
    session.profile.value = const AppUserProfile(
        uid: 'alice', name: 'Alice', email: '', role: 'owner', accountIds: []);
    final firstId = await repo.createAccount('تيست', '', ownerName: 'Alice');
    final secondId = await repo.createAccount('العمل', '', ownerName: 'Alice');
    final first =
        FinancialAccountMapper.fromDoc(await db.doc('accounts/$firstId').get());
    (repo as _Repository).expensiveAccount = secondId;
    session.chooseAccount(first);
    await tester.pumpWidget(GetMaterialApp(home: TreasuryPage(account: first)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('خلاصة الصرفيات'));
    await tester.pumpAndSettle();
    expect(find.text('500 د.ع'), findsNWidgets(2));
    expect(find.text('400 د.ع'), findsOneWidget);
    void expectActive(String name) {
      expect(find.text('نشط'), findsOneWidget);
      expect(
          find.descendant(
              of: find.widgetWithText(ListTile, name),
              matching: find.text('نشط')),
          findsOneWidget);
    }

    await tester.tap(find.text('الحساب المالي النشط • تغيير'));
    await tester.pumpAndSettle();
    expectActive('تيست');
    await tester.tap(find.text('العمل').last);
    await tester.pumpAndSettle();
    expect(find.text('الصندوق المالي • العمل'), findsOneWidget);
    expect(find.text('500 د.ع'), findsNWidgets(2));
    expect(find.text('-850 د.ع'), findsOneWidget);
    expect(find.text('الحساب المالي النشط • تغيير'), findsOneWidget);
    expect(session.activeAccountId, secondId);
    expect(SessionController(preferences).activeAccountId, secondId);
    await tester.tap(find.text('الحساب المالي النشط • تغيير'));
    await tester.pumpAndSettle();
    expectActive('العمل');
    Get.back<void>();
    await tester.pumpAndSettle();
    tester
        .widget<TreasuryActionDock>(find.byType(TreasuryActionDock))
        .onTransfer();
    await tester.pumpAndSettle();
    expect(find.text('ترحيل من صندوق العمل إلى المحفظة'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const GetMaterialApp(home: HomeWalletPage()));
    await tester.pumpAndSettle();
    expect(tester.widget<WalletPage>(find.byType(WalletPage)).account?.id,
        secondId);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'owner keeps a balance then transfers from a closed summary later',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final db = FakeFirebaseFirestore();
    final repo = Get.put<AppRepository>(_Repository(db));
    final session =
        Get.put(SessionController(await SharedPreferences.getInstance()));
    session.profile.value = const AppUserProfile(
        uid: 'alice', name: 'Alice', email: '', role: 'owner', accountIds: []);
    final source = await repo.createAccount('الأول', '', ownerName: 'Alice');
    await db.doc('accounts/$source').update({'totalExpenses': 100});
    await db
        .doc('accounts/$source/advances/income')
        .set({'clientUid': 'alice', 'amount': 500, 'direction': 'received'});
    final from = (await db.collection('accounts/$source/treasuries').get())
        .docs
        .single
        .reference;
    await from.update({'balance': 260});
    final initial =
        FinancialAccountMapper.fromDoc(await db.doc('accounts/$source').get());
    await tester.pumpWidget(
        GetMaterialApp(home: ExpenseSummaryPage(initialAccount: initial)));
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      final button = find.text(label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tap('اعتماد الخلاصة وإغلاق الحساب');
    await tap('إبقاء في الصندوق');
    await tap('إغلاق واعتماد');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect((await from.get()).get('balance'), 260);
    final target = await repo.createAccount('الثاني', '', ownerName: 'Alice');
    await tester.pumpAndSettle();
    await tap('إدارة المتبقي');
    await tap('ترحيل إلى الثاني');
    await tap('تأكيد الترحيل');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect((await from.get()).get('balance'), 0);
    expect(
        (await db.collection('accounts/$target/treasuries').get())
            .docs
            .single
            .get('balance'),
        260);
    expect((await db.doc('accounts/$source').get()).get('finalSummary'), 400);
    expect(find.text('إدارة المتبقي'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
