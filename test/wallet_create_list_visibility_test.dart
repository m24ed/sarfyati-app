import 'package:sarfiyat_app/features/wallet/domain/wallet_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/wallet/wallet_page.dart';
import 'package:sarfiyat_app/features/home/home_shell.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

class _Repository extends AppRepository {
  _Repository([FakeFirebaseFirestore? db])
      : super(
            auth: MockFirebaseAuth(
                mockUser: MockUser(uid: 'test'), signedIn: true),
            firestore: db ?? FakeFirebaseFirestore());
  @override
  Stream<double> watchWalletBalance() => Stream.value(0);
}

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  tearDown(() => Get.reset());
  testWidgets(
      'latest list follows purchase insertion even for a backdated purchase',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = FakeFirebaseFirestore();
    Get.put<AppRepository>(_Repository(db));
    Get.put<WalletRepository>(Get.find<AppRepository>());
    final wallet = db.doc('users/test/wallets/personal');
    final first = Timestamp.fromDate(DateTime(2026, 1, 1));
    final second = Timestamp.fromDate(DateTime(2026, 2, 1));
    await wallet.collection('lists').doc('a').set({
      'name': 'السوق',
      'sortOrder': 0,
      'createdAt': first,
      'total': 5000,
    });
    await wallet.collection('lists').doc('b').set({
      'name': 'البيت',
      'sortOrder': 1,
      'createdAt': first,
      'total': 7000,
    });
    await wallet.collection('transactions').doc('a').set({
      'type': 'expense',
      'listId': 'a',
      'title': 'شراء سابق',
      'date': second,
      'createdAt': first,
      'amount': 5000,
    });
    await tester.pumpWidget(GetMaterialApp(
        theme: AppTheme.dark,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: WalletPage(account: null, embedded: true),
        )));
    await tester.pumpAndSettle();
    expect(find.text('السوق'), findsOneWidget);
    await wallet.collection('transactions').doc('b').set({
      'type': 'expense',
      'listId': 'b',
      'title': 'شراء جديد',
      'date': first,
      'createdAt': second,
      'amount': 7000,
    });
    await tester.pumpAndSettle();
    expect(find.text('السوق'), findsOneWidget);
    expect(find.text('شراء جديد'), findsOneWidget);
    for (final id in ['c', 'd', 'd']) {
      await wallet
          .collection('lists')
          .doc(id)
          .set({'name': id, 'createdAt': first});
      await wallet.collection('transactions').add({
        'type': 'expense',
        'listId': id,
        'date': first,
        'createdAt': Timestamp.fromDate(DateTime(2026, 3, id == 'c' ? 1 : 2)),
        'amount': 100
      });
    }
    await tester.pumpAndSettle();
    expect(find.text('d'), findsOneWidget);
    expect(find.text('c'), findsOneWidget);
    final rail = find.byKey(const ValueKey('recent-wallet-lists'));
    final newest = find.byKey(const ValueKey('wallet-recent-d'));
    final oldest = find.byKey(const ValueKey('wallet-recent-a'));
    final square = tester.getSize(newest);
    expect(square.width, square.height);
    expect(square.width, lessThan(150));
    expect(tester.getTopLeft(newest).dy,
        tester.getTopLeft(find.byKey(const ValueKey('wallet-recent-c'))).dy);
    expect(oldest.hitTestable(), findsNothing);
    await tester.drag(rail, const Offset(260, 0));
    await tester.pumpAndSettle();
    expect(oldest.hitTestable(), findsOneWidget);
    expect(find.text('السوق'), findsOneWidget);
    final pocket = find.byKey(const ValueKey('mobile-wallet-pocket'));
    final position = tester.getTopLeft(pocket);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(pocket), position);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('البيت'));
    await tester.pumpAndSettle();
    expect(find.text('فواتير القائمة'), findsOneWidget);
    expect(find.text('إضافة مشتريات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('wallet creation stays above home navigation and opens form',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Get.put<AppRepository>(_Repository());
    Get.put<WalletRepository>(Get.find<AppRepository>());
    await tester.pumpWidget(GetMaterialApp(
        theme: AppTheme.dark,
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
                extendBody: true,
                body: const WalletPage(account: null, embedded: true),
                bottomNavigationBar: GlassNavigationDock(
                    selectedIndex: 2, onSelected: (_) {}, onAdd: () {})))));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('نظرة عامة'), findsNothing);
    expect(find.text('الحركات'), findsOneWidget);
    expect(find.text('إيداع'), findsOneWidget);
    expect(find.text('ترحيل'), findsOneWidget);
    expect(find.text('تقرير'), findsOneWidget);
    expect(
        tester
            .getSize(find.byKey(const ValueKey('mobile-wallet-pocket')))
            .height,
        lessThan(210));
    final actionPositions = ['إيداع', 'ترحيل', 'المشتريات', 'تقرير', 'إدارة']
        .map((label) => tester.getCenter(find.text(label)).dx)
        .toList();
    expect(
        actionPositions,
        orderedEquals(
            actionPositions.toList()..sort((a, b) => b.compareTo(a))));
    expect(find.text('إضافة صورة'), findsNothing);
    expect(find.text('إدارة المحفظة'), findsNothing);
    expect(tester.getCenter(find.text('إدارة')).dy,
        tester.getCenter(find.text('تقرير')).dy);
    await tester.tap(find.text('إدارة'));
    await tester.pumpAndSettle();
    expect(find.text('عرض القوائم المؤرشفة'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();
    await tester.tap(find.text('إيداع'));
    await tester.pumpAndSettle();
    expect(find.text('مصدر الأموال'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();
    await tester.tap(find.text('المشتريات').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('قوائم المشتريات'), findsOneWidget);
    await tester.tap(find.text('الفواتير'));
    await tester.pumpAndSettle();
    expect(find.text('إضافة صورة'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();
    final button = find.text('إنشاء قائمة مشتريات');
    expect(button.hitTestable(), findsOneWidget);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('قائمة مشتريات جديدة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
