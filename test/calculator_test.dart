import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/core/utils/calculator.dart';
import 'package:sarfiyat_app/core/widgets/calculator_sheet.dart';

void main() {
  setUpAll(() async {
    final fonts = FontLoader('IBMPlexSansArabic');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      fonts.addFont(
          rootBundle.load('assets/fonts/IBMPlexSansArabic-$weight.ttf'));
    }
    await fonts.load();
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
  });
  test('arithmetic precedence, decimals, percentage and negative results', () {
    expect(evaluateCalculator('12500+17000+3500'), 33000);
    expect(evaluateCalculator('2+3×4'), 14);
    expect(evaluateCalculator('200×10%'), 20);
    expect(evaluateCalculator('0.1+0.2'), closeTo(.3, 1e-12));
    expect(evaluateCalculator('2−5'), -3);
    expect(evaluateCalculator('2×−5'), -10);
    expect(evaluateCalculator('1÷4'), .25);
    for (final expression in [
      '1÷0',
      '3+',
      '.',
      '1..2',
      'NaN',
      '1e99',
      '1;exit()',
      '1000000000001'
    ]) {
      expect(() => evaluateCalculator(expression), throwsFormatException);
    }
  });

  Future<void> press(WidgetTester tester, String key) async {
    final button = find.byKey(ValueKey('calculator-key-$key'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('field result and cancel preserve form semantics',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = TextEditingController(text: '25');
    var changes = 0;
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: TextField(
              controller: controller,
              decoration: InputDecoration(
                  suffixIcon: CalculatorFieldButton(
                      controller: controller, onChanged: () => changes++))),
        )));
    await tester.tap(find.byTooltip('حاسبة السعر'));
    await tester.pumpAndSettle();
    for (final key in [
      'AC',
      '1',
      '2',
      '5',
      '0',
      '0',
      '+',
      '1',
      '7',
      '0',
      '0',
      '0',
      '+',
      '3',
      '5',
      '0',
      '0'
    ]) {
      await press(tester, key);
    }
    await tester.ensureVisible(find.text('استخدام النتيجة'));
    await tester.tap(find.text('استخدام النتيجة'));
    await tester.pumpAndSettle();
    expect(controller.text, '33,000');
    expect(changes, 1);
    await tester.tap(find.byTooltip('حاسبة السعر'));
    await tester.pumpAndSettle();
    await press(tester, '7');
    await tester.tap(find.byTooltip('إغلاق الحاسبة'));
    await tester.pumpAndSettle();
    expect(controller.text, '33,000');
    expect(changes, 1);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets(
      'narrow RTL calculator scrolls with large text and invalid result',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: MediaQuery(
          data: const MediaQueryData(
              size: Size(320, 568), textScaler: TextScaler.linear(1.3)),
          child: const Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(body: CalculatorPanel(useResult: true))),
        )));
    for (final key in ['1', '÷', '0', '=']) {
      await press(tester, key);
    }
    expect(find.text('لا يمكن القسمة على صفر'), findsOneWidget);
    final use = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'استخدام النتيجة'));
    expect(use.onPressed, isNull);
    await press(tester, 'AC');
    await press(tester, '2');
    await press(tester, '±');
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'استخدام النتيجة'))
            .onPressed,
        isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('calculator visual preview', (tester) async {
    tester.view.physicalSize = const Size(420, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: RepaintBoundary(
          key: const ValueKey('preview'),
          child: const Directionality(
              textDirection: TextDirection.rtl, child: CalculatorPage()),
        )));
    for (final key in [
      '1',
      '2',
      '5',
      '0',
      '0',
      '+',
      '1',
      '7',
      '0',
      '0',
      '0',
      '+',
      '3',
      '5',
      '0',
      '0'
    ]) {
      await press(tester, key);
    }
    expect(tester.takeException(), isNull);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('preview')));
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory('tmp').create(recursive: true);
      await File('tmp/calculator-preview.png')
          .writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
  });
}
