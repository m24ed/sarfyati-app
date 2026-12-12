import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sarfiyat_app/core/controllers/session_controller.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/features/home/home_shell.dart';
import 'package:sarfiyat_app/features/home/quick_access_drawer.dart';
import 'package:sarfiyat_app/features/home/quick_access_menu.dart';

class PreviewSession extends GetxController implements SessionController {
  @override
  final profile = Rxn<AppUserProfile>(const AppUserProfile(
      uid: 'preview',
      name: 'أحمد محمد',
      email: '',
      role: 'owner',
      accountIds: []));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('real menu switches all home tabs, scrolls and fits large text',
      (tester) async {
    Get.testMode = true;
    Get.put<SessionController>(PreviewSession());
    final navigation = Get.put(HomeNavigationController());
    addTearDown(Get.reset);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await (FontLoader('IBMPlexSansArabic')
          ..addFont(
              rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf')))
        .load();
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    await (FontLoader('packages/solar_icons/SolarIconsOutline')
          ..addFont(rootBundle
              .load('packages/solar_icons/fonts/SolarIconsOutline.ttf')))
        .load();
    final captureKey = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: RepaintBoundary(
          key: captureKey,
          child: Obx(() {
            final index = navigation.index.value;
            return QuickAccessDrawer(
              menu: (context, close) =>
                  QuickAccessMenu(navigation: navigation, close: close),
              child: Scaffold(
                  body: Builder(
                      builder: (context) => Center(
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                Text('Page $index'),
                                IconButton(
                                    tooltip: 'Open',
                                    onPressed: () =>
                                        QuickAccessDrawer.open(context),
                                    icon: const Icon(Icons.person)),
                              ])))),
            );
          })),
    ));
    await tester.tap(find.byTooltip('Open'));
    await tester.pumpAndSettle();
    if (const bool.fromEnvironment('CAPTURE_UI')) {
      await tester.runAsync(() async {
        final boundary = captureKey.currentContext!.findRenderObject()
            as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory('tmp/ui-repair').create(recursive: true);
        await File('tmp/ui-repair/quick-access-drawer.png')
            .writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    for (final entry in ['الرئيسية', 'الحسابات', 'المحفظة', 'حسابي'].indexed) {
      final tile = find.widgetWithText(ListTile, entry.$2);
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(navigation.index.value, entry.$1);
      expect(find.text('Page ${entry.$1}').hitTestable(), findsOneWidget);
      await tester.dragFrom(const Offset(370, 450), const Offset(-310, 0));
      await tester.pumpAndSettle();
    }
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.7;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    final logout = find.widgetWithText(ListTile, 'تسجيل الخروج');
    await tester.scrollUntilVisible(logout, 400,
        scrollable: find.descendant(
            of: find.byType(QuickAccessMenu),
            matching: find.byType(Scrollable)));
    await tester.pumpAndSettle();
    expect(logout.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
