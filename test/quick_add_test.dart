import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/features/home/home_shell.dart';
import 'package:sarfiyat_app/features/home/quick_add_flow.dart';

void main() {
  testWidgets('quick selector handles loading, empty, updates and selection',
      (tester) async {
    final stream = StreamController<List<String>>();
    String? selected;
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
            builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () async {
                        selected = await showQuickChoice<String>(
                            context: context,
                            title: 'اختر القائمة',
                            subtitle: 'الحساب',
                            stream: stream.stream,
                            label: (v) => v,
                            emptyMessage: 'لا توجد قوائم');
                      },
                      child: const Text('open')),
                ))));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    stream.add([]);
    await tester.pumpAndSettle();
    expect(find.text('لا توجد قوائم'), findsOneWidget);
    stream.add(['قائمة السفر', 'مشتريات البيت']);
    await tester.pumpAndSettle();
    await tester.tap(find.text('مشتريات البيت'));
    await tester.pumpAndSettle();
    expect(selected, 'مشتريات البيت');
    await tester.pumpWidget(const SizedBox());
    unawaited(stream.close());
  });

  testWidgets('quick tools scroll on small phone and cancel without action',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
            builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () => showHomeQuickAdd(context),
                      child: const Text('open')),
                ))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('مصروف حساب'), findsOneWidget);
    await tester.ensureVisible(find.text('الحاسبة'));
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.text('الحاسبة'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
