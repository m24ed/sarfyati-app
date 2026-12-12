import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/core/widgets/finance_cards.dart';
import 'package:sarfiyat_app/core/widgets/financial_detail.dart';

void main() {
  testWidgets(
      'unboxed detail summaries preserve amounts, PDF and privacy on narrow screens',
      (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var pdf = 0;
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: FinancialDetailScaffold(
          appBar: AppBar(title: const Text('التفاصيل')),
          body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: ListView(children: [
                AccountFinanceSummaryCard(
                    flat: true,
                    accountName: 'حساب تجريبي',
                    totalExpenses: 33173,
                    distributedAdvances: 5000,
                    listsCount: 2,
                    onPreviewPdf: () => pdf++),
                ExpenseListHeroCard(
                    flat: true,
                    listName: 'قائمة فرعية',
                    total: 245000,
                    privateList: true,
                    onPreviewPdf: () => pdf++),
              ])),
        )));
    expect(find.byType(ClassyFinanceCardSurface), findsNothing);
    expect(find.textContaining('33,173'), findsOneWidget);
    expect(find.text('5,000 د.ع'), findsOneWidget);
    expect(find.text('عدد القوائم'), findsOneWidget);
    expect(find.text('المصروف الخاص'), findsOneWidget);
    expect(find.textContaining('245,000'), findsOneWidget);
    await tester.tap(find.byTooltip('معاينة تقرير الحساب PDF'));
    await tester.tap(find.byTooltip('معاينة ملف PDF'));
    expect(pdf, 2);
    await tester.tap(find.byTooltip('إخفاء الأرقام'));
    await tester.pump();
    expect(find.textContaining('33,173'), findsNothing);
    expect(find.text('••••'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
