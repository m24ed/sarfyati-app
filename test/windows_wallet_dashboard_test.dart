import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/controllers/session_controller.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/core/utils/formatters.dart';
import 'package:sarfiyat_app/core/widgets/desktop_detail_workspace.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/data/local_database_service.dart';
import 'package:sarfiyat_app/features/desktop_dashboard/desktop_dashboard_page.dart';
import 'package:sarfiyat_app/features/wallet/domain/wallet_repository.dart';
import 'package:sarfiyat_app/features/wallet/wallet_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session_cache_test.dart' show MemoryCache;

void main() {
  testWidgets(
    'Windows wallet shows live personal lists, opens and creates them',
    (tester) async {
      await initializeDateFormatting('ar');
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1180, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(Get.reset);
      final db = FakeFirebaseFirestore();
      final auth =
          MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'owner'));
      final repo = Get.put(AppRepository(firestore: db, auth: auth));
      final phoneRepo = AppRepository(firestore: db, auth: auth);
      Get.put<WalletRepository>(repo);
      Get.put<LocalDatabaseService>(MemoryCache());
      SharedPreferences.setMockInitialValues({});
      final session =
          Get.put(SessionController(await SharedPreferences.getInstance()));
      session.profile.value = const AppUserProfile(
          uid: 'owner', name: 'مالك', email: '', role: 'owner', accountIds: []);
      final wallet = db.doc('users/owner/wallets/personal');
      await wallet.set({'balance': 30000, 'dataVersion': 2});
      await wallet.collection('lists').doc('home').set({
        'name': 'مشتريات البيت',
        'total': 7500,
        'createdAt': DateTime(2026, 10, 20),
        'sortOrder': 0,
      });
      await wallet.collection('expenses').doc('market').set({
        'listId': 'home',
        'itemName': 'مشتريات السوق',
        'unitPrice': 7500,
        'quantity': 1,
        'date': DateTime(2026, 10, 20),
      });
      await db.doc('users/other/wallets/personal/lists/private').set({
        'name': 'قائمة حساب آخر',
      });
      await tester.pumpWidget(GetMaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: DesktopDashboardPage(session: session, repository: repo),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('المحفظة'));
      await tester.pumpAndSettle();
      expect(find.text('قوائم المشتريات'), findsOneWidget);
      expect(find.text('sarfiyati'), findsOneWidget);
      expect(find.text('مشتريات البيت'), findsOneWidget);
      expect(find.text(formatAmount(7500)), findsOneWidget);
      expect(find.text('قائمة حساب آخر'), findsNothing);
      expect(find.text('حركات المحفظة'), findsOneWidget);
      expect(tester.getCenter(find.text('قوائم المشتريات')).dx,
          greaterThan(tester.getCenter(find.text('حركات المحفظة')).dx));

      await phoneRepo.updateWalletListName(
          listId: 'home', name: 'مشتريات البيت المحدثة');
      await tester.pumpAndSettle();
      final list = find.text('مشتريات البيت المحدثة');
      expect(list, findsOneWidget);
      await tester.tap(list);
      await tester.pumpAndSettle();
      expect(find.byType(WalletListDetailPage), findsOneWidget);
      expect(find.text('مشتريات السوق'), findsOneWidget);
      await tester.tap(find.byType(BackButton).first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('عرض كل القوائم'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeWalletPage), findsOneWidget);
      expect(list.hitTestable(), findsOneWidget);
      await tester.tap(find.byType(BackButton).first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('إنشاء قائمة مشتريات'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'قائمة من ويندوز');
      await tester.tap(find.text('إنشاء'));
      await tester.pumpAndSettle();
      expect(find.text('قائمة من ويندوز'), findsOneWidget);
      expect((await phoneRepo.watchWalletLists().first).map((l) => l.name),
          contains('قائمة من ويندوز'));

      tester.view.physicalSize = const Size(420, 840);
      await tester.pumpAndSettle();
      expect(list.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
    skip: !isDesktopDashboard,
  );
}
