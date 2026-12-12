import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/core/models/personal_planner.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/features/notifications/notifications_controller.dart';
import 'package:sarfiyat_app/features/notifications/notifications_page.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await (FontLoader('IBMPlexSansArabic')
          ..addFont(
              rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf')))
        .load();
    await (FontLoader('packages/solar_icons/SolarIconsOutline')
          ..addFont(rootBundle
              .load('packages/solar_icons/fonts/SolarIconsOutline.ttf')))
        .load();
  });
  tearDown(() => Get.reset());
  test(
      'task notices exclude completed and distant dates and change identity on reschedule',
      () {
    final now = DateTime(2026, 9, 21, 12);
    PlannerItem task(String id, DateTime date, {bool done = false}) =>
        PlannerItem(id, {
          'kind': 'task',
          'title': 'مهمة',
          'done': done,
          'reminderAt': Timestamp.fromDate(date)
        });
    final items = buildNotices(now: now, tasks: [
      task('late', now.subtract(const Duration(days: 2))),
      task('next', now.add(const Duration(days: 2))),
      task('far', now.add(const Duration(days: 5))),
      task('done', now, done: true)
    ]);
    expect(items.length, 2);
    expect(items.first.id, startsWith('task:late:'));
    expect(buildNotices(now: now, tasks: [task('next', now)]).single.id,
        isNot(items.last.id));
  });
  testWidgets('notifications support read filtering and clear on sign out',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = FakeFirebaseFirestore();
    final auth =
        MockFirebaseAuth(mockUser: MockUser(uid: 'alice'), signedIn: true);
    await db.doc('users/alice/planner/t').set({
      'kind': 'task',
      'title': 'مراجعة الفاتورة',
      'reminderAt': Timestamp.fromDate(DateTime.now()),
      'done': false
    });
    final controller = Get.put(NotificationsController(
        AppRepository(auth: auth, firestore: db), prefs));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final captureKey = GlobalKey();
    await tester.pumpWidget(GetMaterialApp(
        theme: AppTheme.dark,
        home: RepaintBoundary(
            key: captureKey,
            child: const Directionality(
                textDirection: TextDirection.rtl,
                child: NotificationsPage()))));
    await tester.pumpAndSettle();
    expect(find.text('مراجعة الفاتورة'), findsOneWidget);
    expect(controller.unreadCount, 1);
    if (const bool.fromEnvironment('CAPTURE_UI')) {
      await tester.runAsync(() async {
        final image = await (captureKey.currentContext!.findRenderObject()
                as RenderRepaintBoundary)
            .toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('tmp/ui-repair/notifications.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.tap(find.byTooltip('تحديد الكل كمقروء'));
    await tester.pumpAndSettle();
    expect(controller.unreadCount, 0);
    expect(prefs.getStringList('notifications.read:alice'), hasLength(1));
    await tester.tap(find.text('غير المقروءة (0)'));
    await tester.pumpAndSettle();
    expect(find.text('أنت متابع كل شيء'), findsOneWidget);
    await auth.signOut();
    await tester.pumpAndSettle();
    expect(controller.items, isEmpty);
    expect(controller.readIds, isEmpty);
    expect(tester.takeException(), isNull);
    await Get.delete<NotificationsController>();
  });
}
