import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/features/home/home_shell.dart';

double contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return first > second
      ? (first + .05) / (second + .05)
      : (second + .05) / (first + .05);
}

void main() {
  for (final dark in [true]) {
    testWidgets('FinTech readable text and financial semantics, dark=$dark',
        (tester) async {
      final theme = AppTheme.dark;
      await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Builder(builder: (context) {
            for (final color in [
              AppColors.primary,
              AppColors.success,
              AppColors.danger,
              AppColors.accent
            ]) {
              expect(
                  contrast(AppColors.foreground(context, color),
                      theme.colorScheme.surface),
                  greaterThanOrEqualTo(4.5));
            }
            expect(
                contrast(
                    theme.colorScheme.onSurface, theme.colorScheme.surface),
                greaterThanOrEqualTo(4.5));
            expect(
                contrast(theme.colorScheme.onSurfaceVariant,
                    theme.colorScheme.surface),
                greaterThanOrEqualTo(4.5));
            expect(contrast(Colors.white, theme.colorScheme.primary),
                greaterThanOrEqualTo(4.5));
            return const Scaffold();
          })));
    });
  }

  testWidgets('desktop navigation is RTL and keeps content state on resize',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var selected = 0;
    var adds = 0;
    final field = TextEditingController(text: 'مسودة محفوظة');
    addTearDown(field.dispose);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                      body: ResponsiveHomeLayout(
                    selectedIndex: selected,
                    onSelected: (value) => setState(() => selected = value),
                    onAdd: () => adds++,
                    child: Center(child: TextField(controller: field)),
                  ))),
        )));
    final rail = find.byType(NavigationRail);
    expect(tester.getRect(rail).left,
        greaterThan(tester.getRect(find.byType(TextField)).right - 1));
    await tester.tap(find.text('حسابي'));
    await tester.pumpAndSettle();
    expect(selected, 3);
    await tester.tap(find.byTooltip('إضافة سريعة'));
    expect(adds, 1);
    final state = tester.state(find.byType(EditableText));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail, skipOffstage: false), findsNothing);
    expect(identical(state, tester.state(find.byType(EditableText))), isTrue);
    expect(field.text, 'مسودة محفوظة');
    expect(tester.takeException(), isNull);
  });
  testWidgets('table supports wrapped text at large text scale',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: Scaffold(
          body: SingleChildScrollView(
            child: DataTable(
              columns: const [DataColumn(label: Text('المعاملة'))],
              rows: const [
                DataRow(cells: [
                  DataCell(SizedBox(
                    width: 180,
                    child: Text('تفاصيل المعاملة المالية على عدة أسطر'),
                  ))
                ])
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(DataTable)).height, greaterThan(100));
  });

  testWidgets('short desktop navigation scrolls to the last destination',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var selected = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
            body: StatefulBuilder(
          builder: (context, setState) => ResponsiveHomeLayout(
            selectedIndex: selected,
            onSelected: (value) => setState(() => selected = value),
            onAdd: () {},
            child: const SizedBox.expand(),
          ),
        )),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('حسابي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حسابي'));
    await tester.pumpAndSettle();
    expect(selected, 3);
    expect(tester.takeException(), isNull);
  });
}
