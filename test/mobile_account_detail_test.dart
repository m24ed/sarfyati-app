import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sarfiyat_app/core/controllers/session_controller.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/data/local_database_service.dart';
import 'package:sarfiyat_app/features/accounts/account_detail_page.dart';
import 'package:sarfiyat_app/features/wallet/domain/wallet_repository.dart';
import 'session_cache_test.dart' show MemoryCache;

void main() {
  testWidgets('compact account links, privacy and direct entry',
      (tester) async {
    await initializeDateFormatting('ar');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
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
    await tester
        .pumpWidget(GetMaterialApp(home: AccountDetailPage(account: a)));
    await tester.pumpAndSettle();
    expect(find.text('مشروع'), findsOneWidget);
    expect(find.text('ملخص الحساب المالي'), findsNothing);
    expect(tester.widget<TabBar>(find.byType(TabBar)).tabs.length, 2);
    await tester.tap(find.byTooltip('إخفاء الأرقام'));
    await tester.pump();
    expect(find.text('••••'), findsOneWidget);
    for (final shortcut in ['العملاء', 'السلف الموزعة']) {
      await tester.tap(find.byTooltip(shortcut));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, shortcut), findsOneWidget);
      if (shortcut == 'السلف الموزعة') {
        expect(find.text('لا توجد سلف موزعة'), findsOneWidget);
        final button = find.widgetWithText(FilledButton, 'تسجيل سلفة');
        expect(tester.getBottomLeft(button).dy, closeTo(780, 1));
        expect(tester.getBottomLeft(find.text('لا توجد سلف موزعة')).dy,
            lessThan(tester.getTopLeft(button).dy));
      }
      Get.back<void>();
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('مصروف خاص'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة مصروف'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsWidgets);
    Get.back<void>();
    await tester.pumpAndSettle();
    expect((await db.collection('accounts/a/lists').get()).docs, isEmpty);
    await db.doc('accounts/a/lists/l').set({
      'name': 'قائمة السوق',
      'kind': 'regular',
      'createdByUid': 'owner',
      'total': 25,
      'createdAt': DateTime(2026)
    });
    await db.doc('accounts/a/lists/l/sublists/s').set({
      'name': 'قائمة فرعية للاختبار',
      'listId': 'l',
      'createdByUid': 'owner',
      'total': 5,
      'createdAt': DateTime(2026)
    });
    await tester.tap(find.text('القوائم'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('قائمة السوق'));
    await tester.pumpAndSettle();
    expect(find.text('قائمة السوق'), findsOneWidget);
    expect(
        tester
            .widget<TabBar>(find.byType(TabBar))
            .tabs
            .map((w) => (w as Tab).text),
        ['مصاريف مباشرة', 'قوائم فرعية', 'فواتير']);
    await tester.tap(find.text('فواتير'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('العملاء المضافون'));
    await tester.pumpAndSettle();
    expect(find.text('إضافة عميل'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 2);
    await tester.tap(find.text('قوائم فرعية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('قائمة فرعية للاختبار'));
    await tester.pumpAndSettle();
    expect(tester.widget<TabBar>(find.byType(TabBar)).tabs.length, 2);
    await tester.tap(find.byTooltip('العملاء المضافون'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'العملاء المضافون'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
