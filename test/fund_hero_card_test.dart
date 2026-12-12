import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/widgets/finance_cards.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';

void main() {
  Widget card({
    required double balance,
    double? received,
    double? granted,
  }) =>
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 380,
              height: 182,
              child: FundHeroCard(
                total: balance,
                receivedTotal: received,
                grantedTotal: granted,
                onAddAdvance: () {},
              ),
            ),
          ),
        ),
      );

  testWidgets('home fund card shows current balance', (tester) async {
    await tester.pumpWidget(card(balance: 400));

    expect(find.text('قيمة الصندوق الحالية'), findsOneWidget);
    expect(find.textContaining('400'), findsOneWidget);
    expect(find.text('السلف المستلمة'), findsNothing);
    expect(find.text('السلف الصادرة'), findsNothing);
  });

  testWidgets('details fund card shows received balance and granted totals',
      (tester) async {
    await tester.pumpWidget(
      card(balance: 400, received: 500, granted: 100),
    );

    expect(find.text('السلف المستلمة'), findsOneWidget);
    expect(find.text('الرصيد الحالي'), findsOneWidget);
    expect(find.text('السلف الصادرة'), findsOneWidget);
    expect(find.textContaining('500'), findsOneWidget);
    expect(find.textContaining('400'), findsOneWidget);
    expect(find.textContaining('100'), findsOneWidget);
  });

  testWidgets('owner account card shows expenses advances and lists count',
      (tester) async {
    var previewRequested = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 380,
              height: 154,
              child: AccountFinanceSummaryCard(
                accountName: 'صرفيات شهر 6',
                totalExpenses: 750000,
                distributedAdvances: 125000,
                listsCount: 4,
                onPreviewPdf: () => previewRequested = true,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('ملخص الحساب المالي'), findsOneWidget);
    expect(find.text('صرفيات شهر 6'), findsOneWidget);
    expect(find.text('مجموع الصرفيات'), findsOneWidget);
    expect(find.text('السلف الموزعة'), findsOneWidget);
    expect(find.text('عدد القوائم'), findsOneWidget);
    expect(find.textContaining('750,000'), findsOneWidget);
    expect(find.textContaining('125,000'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);

    await tester.tap(find.byIcon(SolarIconsOutline.fileDownload));
    expect(previewRequested, isTrue);
  });

  testWidgets(
      'owner account card uses a danger accent on navy when expenses exceed advances',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 380,
            height: 154,
            child: AccountFinanceSummaryCard(
              accountName: 'حساب مشتريات',
              totalExpenses: 750000,
              distributedAdvances: 125000,
              receivedAdvances: 500000,
              listsCount: 4,
              onPreviewPdf: () {},
            ),
          ),
        ),
      ),
    );

    final surface = tester.widget<ClassyFinanceCardSurface>(
      find.byType(ClassyFinanceCardSurface),
    );
    expect(surface.colors, everyElement(AppColors.navy));
    expect(surface.accent, AppColors.dangerLight);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expense list card shows total and opens PDF preview',
      (tester) async {
    var previewRequested = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 380,
              child: ExpenseListHeroCard(
                listName: 'صرفيات الأسبوع الأول',
                total: 245000,
                onPreviewPdf: () => previewRequested = true,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('مبلغ إجمالي القائمة'), findsOneWidget);
    expect(find.text('صرفيات الأسبوع الأول'), findsOneWidget);
    expect(find.textContaining('245,000'), findsOneWidget);

    await tester.tap(find.byIcon(SolarIconsOutline.fileDownload));
    expect(previewRequested, isTrue);
  });

  testWidgets('expense list card renders inside an unbounded list view',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              ExpenseListHeroCard(
                listName: 'صرفيات قبل الزيارة',
                total: 0,
                onPreviewPdf: () {},
              ),
              const SizedBox(height: 24),
              const Text('لا توجد عناصر'),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(ExpenseListHeroCard)).height,
      greaterThan(120),
    );
    expect(find.text('صرفيات قبل الزيارة'), findsOneWidget);
    expect(find.text('لا توجد عناصر'), findsOneWidget);
  });
}
