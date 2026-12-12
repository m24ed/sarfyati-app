import 'package:sarfiyat_app/features/accounts/accounts_page.dart';
import 'package:sarfiyat_app/features/treasury/treasury_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sarfiyat_app/core/controllers/session_controller.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/core/widgets/desktop_detail_workspace.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/data/local_database_service.dart';
import 'package:sarfiyat_app/features/accounts/account_detail_page.dart';
import 'package:sarfiyat_app/features/accounts/list_detail_page.dart';
import 'package:sarfiyat_app/features/wallet/wallet_page.dart';
import 'package:sarfiyat_app/features/wallet/domain/wallet_repository.dart';
import 'session_cache_test.dart' show MemoryCache;

void main() {
  testWidgets(
      'Windows account, account list, wallet and purchase list use detail workspaces',
      (tester) async {
    await initializeDateFormatting('ar');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 920);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = FakeFirebaseFirestore();
    final repo = Get.put(AppRepository(
        firestore: db,
        auth: MockFirebaseAuth(
            signedIn: true, mockUser: MockUser(uid: 'owner'))));
    Get.put<WalletRepository>(repo);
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
    addTearDown(Get.reset);
    await db
        .doc('users/owner/wallets/personal')
        .set({'balance': 100, 'dataVersion': 2});
    await db
        .doc('accounts/a')
        .set({'ownerUid': 'owner', 'name': 'مشروع', 'ownerName': 'مالك'});
    await db
        .doc('accounts/a/treasuries/t')
        .set({'ownerUid': 'owner', 'balance': 100});
    final a = FinancialAccount(
        id: 'a',
        name: 'مشروع',
        description: '',
        ownerUid: 'owner',
        archived: false,
        totalExpenses: 0,
        createdAt: DateTime.now());
    final list = ExpenseListRecord(
        id: 'l',
        name: 'المواد',
        kind: ListKind.regular,
        createdByUid: 'owner',
        total: 0,
        createdAt: DateTime.now());
    for (final (page, tab) in <(Widget, String)>[
      (const AccountsPage(), 'الأرشيف'),
      (TreasuryPage(account: a), 'خلاصة الصرفيات'),
      (AccountDetailPage(account: a), 'المصروف الخاص'),
      (ListDetailPage(account: a, list: list), 'الفواتير'),
      (WalletPage(account: a), 'الحركات'),
      (WalletListDetailPage(list: list), 'الفواتير')
    ]) {
      await tester.pumpWidget(MaterialApp(
          key: ValueKey(page.runtimeType),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Builder(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => page)),
                      child: const Text('فتح'))))));
      await tester.tap(find.text('فتح'));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopDetailWorkspace), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, tab).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: page.runtimeType.toString());
      await tester.tap(find.byType(BackButton).first);
      await tester.pumpAndSettle();
      expect(find.text('فتح'), findsOneWidget);
    }
  }, skip: !isDesktopDashboard);
}
