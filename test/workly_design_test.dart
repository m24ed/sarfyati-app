import 'package:sarfiyat_app/features/home/home_shell.dart';
import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/core/widgets/ui_kit.dart';
import 'package:sarfiyat_app/core/widgets/finance_cards.dart';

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
    await (FontLoader('packages/solar_icons/SolarIconsOutline')
          ..addFont(rootBundle
              .load('packages/solar_icons/fonts/SolarIconsOutline.ttf')))
        .load();
  });
  for (final dark in [true]) {
    testWidgets('Workly components render in Arabic, dark=$dark',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        builder: (context, child) => AppCanvas(child: child!),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: DefaultTabController(
              length: 3,
              child: Scaffold(
                bottomNavigationBar: GlassNavigationDock(
                    selectedIndex: 0, onSelected: (_) {}, onAdd: () {}),
                appBar: AppBar(title: const Text('صرفياتي'), actions: [
                  IconButton(
                      onPressed: () {},
                      icon: const Icon(SolarIconsOutline.bell))
                ]),
                body: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionTitle('نظرة عامة'),
                        const SizedBox(height: 16),
                        SizedBox(
                            height: 182,
                            child: AccountFinanceSummaryCard(
                                accountName: 'حساب المنزل',
                                totalExpenses: 1250000,
                                distributedAdvances: 2500000,
                                receivedAdvances: 4000000,
                                listsCount: 8,
                                onPreviewPdf: () {})),
                        const SizedBox(height: 20),
                        const AppSegmentedTabBar(
                            labels: ['الكل', 'المصروفات', 'السلف']),
                        const SizedBox(height: 20),
                        const TextField(
                            decoration: InputDecoration(
                                hintText: 'البحث عن معاملة',
                                prefixIcon: Icon(SolarIconsOutline.magnifier))),
                        const SizedBox(height: 20),
                        SoftCard(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              const SectionTitle('الميزانية الشهرية'),
                              const SizedBox(height: 10),
                              const Text('تم صرف ٦٥٪ من الميزانية'),
                              const SizedBox(height: 14),
                              const LinearProgressIndicator(
                                  value: .65, minHeight: 5),
                              const SizedBox(height: 12),
                              Wrap(spacing: 8, children: const [
                                Chip(label: Text('قيد المتابعة')),
                                Chip(label: Text('مكتمل'))
                              ]),
                            ])),
                        const SizedBox(height: 20),
                        SoftCard(
                            child: Row(children: [
                          const IconBadge(SolarIconsOutline.documentText,
                              color: AppColors.success),
                          const SizedBox(width: 12),
                          const Expanded(child: Text('تم استلام السلفة')),
                          Text('٢٥٠٬٠٠٠ د.ع',
                              style: TextStyle(
                                  color: dark
                                      ? AppColors.successLight
                                      : AppColors.successText)),
                        ])),
                        const SizedBox(height: 20),
                        AppBottomActionButton(
                            label: 'إضافة معاملة',
                            icon: SolarIconsOutline.addCircle,
                            onPressed: () {}),
                      ],
                    )),
              )),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(find.byType(AppCanvas),
          matchesGoldenFile('goldens/workly_${dark ? 'dark' : 'light'}.png'));
    });
  }
}
