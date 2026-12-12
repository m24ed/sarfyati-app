import 'package:firebase_core/firebase_core.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/models/personal_planner.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/core/widgets/ui_kit.dart';
import 'package:sarfiyat_app/features/planner/planner_page.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  Future<void> open(WidgetTester tester, PlannerKind kind,
      Future<void> Function(Map<String, dynamic>) save) async {
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () => showAppBottomSheet<void>(
                        context: context,
                        isDismissible: false,
                        builder: (_) => PlannerForm(kind: kind, onSave: save)),
                    child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('goal requires title and preserves input after failure',
      (tester) async {
    int writes = 0;
    await open(tester, PlannerKind.goal, (data) async {
      writes++;
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    });
    await tester.ensureVisible(find.text('حفظ'));
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(writes, 0);
    await tester.enterText(find.byType(TextField).first, 'شراء هاتف');
    await tester.ensureVisible(find.text('حفظ'));
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(writes, 1);
    expect(find.textContaining('تعذر الاتصال'), findsOneWidget);
    expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'شراء هاتف');
  });
  testWidgets('challenge preset fills title and seven inclusive days',
      (tester) async {
    Map<String, dynamic>? saved;
    await open(tester, PlannerKind.challenge, (data) async {
      saved = data;
    });
    await tester.tap(find.text('أسبوع بدون مطاعم'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('حفظ'));
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(saved!['category'], 'الطعام');
    expect(saved!['subcategory'], 'مطاعم');
    expect(PlannerItem('c', saved!).duration, 7);
  });
  testWidgets('small Arabic goal form preview and scrolling', (tester) async {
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
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(
                key: const ValueKey('preview'),
                child: Scaffold(
                    body: SafeArea(
                        child: PlannerForm(
                            kind: PlannerKind.goal,
                            title: 'حاسوب جديد للعمل',
                            onSave: (_) async {})))))));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('preview')));
      final im = await boundary.toImage();
      final bytes = await im.toByteData(format: ui.ImageByteFormat.png);
      await File('tmp/planner-form-preview.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      im.dispose();
    });
    tester.view.physicalSize = const Size(320, 400);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
