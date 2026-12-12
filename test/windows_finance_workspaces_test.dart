import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sarfiyat_app/core/controllers/session_controller.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/core/models/financial_commitment_models.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/core/widgets/desktop_detail_workspace.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/data/local_database_service.dart';
import 'package:sarfiyat_app/features/accounts/account_detail_page.dart';
import 'package:sarfiyat_app/features/clients/desktop_clients_table.dart';
import 'package:sarfiyat_app/features/commitments/commitments_page.dart';
import 'package:sarfiyat_app/features/wallet/wallet_planning_tab.dart';
import 'session_cache_test.dart' show MemoryCache;

const _dialog = ValueKey('desktop-form-dialog');

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  late FakeFirebaseFirestore db;
  late AppRepository repo;
  late FinancialAccount account;

  Future<void> open(WidgetTester tester, Widget page,
      {double width = 1180}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(GetMaterialApp(
      theme: AppTheme.dark,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: page,
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = Get.put(AppRepository(
      firestore: db,
      auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'owner')),
    ));
    Get.put<LocalDatabaseService>(MemoryCache());
    SharedPreferences.setMockInitialValues({});
    Get.put(SessionController(await SharedPreferences.getInstance()))
            .profile
            .value =
        const AppUserProfile(
            uid: 'owner',
            name: 'مالك',
            email: '',
            role: 'owner',
            accountIds: ['a']);
    await db
        .doc('users/owner/wallets/personal')
        .set({'balance': 100, 'dataVersion': 2});
    await db.doc('accounts/a').set(
        {'ownerUid': 'owner', 'ownerName': 'مالك', 'name': 'حساب المشروع'});
    await db
        .doc('accounts/a/treasuries/t')
        .set({'ownerUid': 'owner', 'balance': 100});
    account = FinancialAccount(
        id: 'a',
        name: 'حساب المشروع',
        description: '',
        ownerUid: 'owner',
        archived: false,
        totalExpenses: 0,
        createdAt: DateTime.now());
  });
  tearDown(Get.reset);

  testWidgets(
      'desktop private expense uses direct entry and cancellation creates no list',
      (tester) async {
    await open(tester, AccountDetailPage(account: account, initialTab: 1));
    expect(find.text('لا توجد مصروفات خاصة'), findsOneWidget);
    await tester.tap(find.text('إضافة مصروف'));
    await tester.pumpAndSettle();
    expect(find.byKey(_dialog), findsOneWidget);
    Navigator.of(tester.element(find.byKey(_dialog))).pop();
    await tester.pumpAndSettle();
    expect((await db.collection('accounts/a/lists').get()).docs, isEmpty);
    expect(tester.takeException(), isNull);
  }, skip: !isDesktopDashboard);

  testWidgets('linked clients are searchable in a desktop table',
      (tester) async {
    await db
        .doc('accounts/a/clients/a')
        .set({'name': 'سارة', 'email': 'sara@example.test'});
    await db
        .doc('accounts/a/clients/b')
        .set({'name': 'ليلى', 'isVirtual': true});
    await open(tester, AccountDetailPage(account: account, initialTab: 2));
    expect(find.byType(DesktopClientsTable), findsOneWidget);
    expect(find.text('ليلى'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'sara');
    await tester.pumpAndSettle();
    expect(find.text('سارة'), findsOneWidget);
    expect(find.text('ليلى'), findsNothing);
  }, skip: !isDesktopDashboard);

  testWidgets('Windows budget dialog saves into the existing budget stream',
      (tester) async {
    await open(
        tester, const FinancialPlanningPage(section: PlanningSection.budget),
        width: 640);
    await tester.tap(find.text('تحديد الميزانية'));
    await tester.pumpAndSettle();
    expect(find.byKey(_dialog), findsOneWidget);
    await tester.enterText(find.byType(TextField), '15000');
    await tester.tap(find.text('حفظ الميزانية'));
    await tester.pumpAndSettle();
    expect(find.text('الميزانية الحالية'), findsOneWidget);
    expect((await repo.watchBudgetPlans().first).single.amount, 15000);
    expect(tester.takeException(), isNull);
  }, skip: !isDesktopDashboard);

  testWidgets(
      'desktop commitment card records an actual payment through the shared command',
      (tester) async {
    await repo.saveDebt(
        partyName: 'التزام تجريبي',
        amount: 500,
        direction: DebtDirection.iOwe,
        startDate: DateTime.now(),
        durationMonths: 6,
        intervalMonths: 1);
    await open(tester, const CommitmentsPage());
    await tester.tap(find.text('تسجيل دفعة'));
    await tester.pumpAndSettle();
    expect(find.byKey(_dialog), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '125');
    await tester.tap(find.text('تأكيد التسديد'));
    await tester.pumpAndSettle();
    final updated = (await repo.watchDebts().first).single;
    expect(updated.remainingAmount, 375);
    expect(updated.payments.single.amount, 125);
    expect(tester.takeException(), isNull);
  }, skip: !isDesktopDashboard);
}
