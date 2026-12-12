import 'package:sarfiyat_app/features/dashboard/home_finance_tools.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/features/dashboard/dashboard_page.dart';
import 'package:sarfiyat_app/features/home/home_shell.dart';
import 'package:sarfiyat_app/features/wallet/wallet_page.dart';
import 'package:sarfiyat_app/core/widgets/ui_kit.dart';

const labels = ['الرئيسية', 'الحسابات', 'المحفظة', 'حسابي'];
final captureKey = GlobalKey();

Widget frame(Widget child, {bool dark = false, double scale = 1}) =>
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          padding: const EdgeInsets.only(top: 24, bottom: 16),
        ),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
      home: RepaintBoundary(key: captureKey, child: child),
    );

Future<void> capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_UI')) return;
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary =
        captureKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('tmp/ui-repair');
    await directory.create(recursive: true);
    await File('${directory.path}/$name.png')
        .writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await (FontLoader('IBMPlexSansArabic')
          ..addFont(
              rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
          ..addFont(
              rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
          ..addFont(
              rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
          ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf')))
        .load();
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    for (final name in ['SolarIconsOutline']) {
      await (FontLoader('packages/solar_icons/$name')
            ..addFont(rootBundle.load('packages/solar_icons/fonts/$name.ttf')))
          .load();
    }
  });

  for (final width in [320.0, 360.0, 384.0, 412.0, 600.0]) {
    testWidgets('navigation fits and switches every tab at $width',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 824));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var selected = 0;
      var additions = 0;
      await tester.pumpWidget(frame(StatefulBuilder(
        builder: (context, setState) => Scaffold(
          bottomNavigationBar: GlassNavigationDock(
            selectedIndex: selected,
            onSelected: (index) => setState(() => selected = index),
            onAdd: () => additions++,
          ),
        ),
      )));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final rail =
          tester.getRect(find.byKey(const ValueKey('navigation-rail')));
      final add = tester.getRect(find.bySemanticsLabel('إضافة سريعة'));
      expect(add.center.dx, closeTo(rail.center.dx, 1));
      expect(add.width, greaterThanOrEqualTo(48));
      for (var i = 0; i < labels.length; i++) {
        final icon =
            tester.widget<Icon>(find.byKey(ValueKey('navigation-icon-$i')));
        expect(icon.size, 24);
        expect(icon.icon!.fontFamily, 'SolarIconsOutline');
      }
      for (var index = 0; index < labels.length; index++) {
        await tester.tap(find.bySemanticsLabel(labels[index]).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(selected, index);
        expect(
          tester.getSemantics(find.byKey(ValueKey('navigation-tab-$index'))),
          matchesSemantics(
            label: labels[index],
            isButton: true,
            isSelected: true,
            hasSelectedState: true,
            hasTapAction: true,
          ),
        );
        expect(find.text(labels[index]), findsOneWidget);
        for (final other in labels.where((label) => label != labels[index])) {
          expect(find.text(other), findsOneWidget);
        }
        final rect = tester.getRect(find.text(labels[index]));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(width));
      }
      await tester.tap(find.bySemanticsLabel('إضافة سريعة'));
      expect(additions, 1);
      if (width == 384) await capture(tester, 'navigation-384');
    });
  }

  testWidgets('mobile shell keeps scroll position and clears the keyboard',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var selected = 0;
    var keyboard = false;
    late StateSetter update;
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(frame(StatefulBuilder(builder: (context, setState) {
      update = setState;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          padding: EdgeInsets.only(bottom: keyboard ? 0 : 34),
          viewPadding: const EdgeInsets.only(bottom: 34),
          viewInsets: EdgeInsets.only(bottom: keyboard ? 280 : 0),
        ),
        child: HomeNavigationScaffold(
          body: IndexedStack(index: selected, children: [
            ListView(controller: scroll, children: const [SizedBox(height: 1600)]),
            const Text('الحساب الثاني'),
          ]),
          bottomNavigationBar: GlassNavigationDock(
            selectedIndex: selected,
            onSelected: (index) => setState(() => selected = index),
            onAdd: () {},
          ),
        ),
      );
    })));
    final rail = find.byKey(const ValueKey('navigation-rail'));
    expect(tester.getRect(rail).width, 360);
    expect(tester.getRect(rail).bottom, 780);
    var previous = 361.0;
    for (final label in ['الرئيسية', 'الحسابات', 'إضافة سريعة', 'المحفظة', 'حسابي']) {
      final rect = tester.getRect(find.bySemanticsLabel(label));
      expect(rect.width, greaterThanOrEqualTo(48));
      expect(rect.height, greaterThanOrEqualTo(48));
      expect(rect.bottom, lessThanOrEqualTo(746));
      expect(rect.center.dx, lessThan(previous));
      previous = rect.center.dx;
    }
    scroll.jumpTo(320);
    for (final label in ['الحسابات', 'الرئيسية']) {
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pump();
    }
    expect(scroll.offset, 320);
    update(() => keyboard = true);
    await tester.pumpAndSettle();
    expect(rail, findsNothing);
    update(() => keyboard = false);
    await tester.pumpAndSettle();
    expect(rail, findsOneWidget);
    expect(scroll.offset, 320);
  });

  testWidgets('shared dashboard card displays only the viewer subtotal', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(frame(Scaffold(body: DashboardContent(
      profile: const AppUserProfile(uid: 'member', name: 'Member', email: '', role: 'client', accountIds: ['a']),
      account: FinancialAccount(id: 'a', name: 'A', description: '', ownerUid: 'owner', archived: false, totalExpenses: 98765, createdAt: DateTime(2026)),
      walletBalance: 0, fundBalance: 0, expensesTotal: 0,
      visibleListTotals: const {'shared': 321},
      lists: [ExpenseListRecordMapper.fromMap('shared', {'name': 'Shared', 'total': 98765, 'createdByUid': 'member'})],
      operations: const [], walletTransactions: const [],
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Shared'), findsOneWidget);
    expect(find.textContaining('321'), findsOneWidget);
    expect(find.textContaining('98,765'), findsNothing);
  });
  testWidgets(
      'dashboard is finite, ordered and scrolls below its full-width hero',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(384, 824));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(frame(Scaffold(
      extendBody: true,
      body: DashboardContent(
        profile: const AppUserProfile(
            uid: 'test',
            name: 'محمد',
            email: '',
            role: 'owner',
            accountIds: [],
            photoUrl: ''),
        account: null,
        walletBalance: 1151000,
        fundBalance: 1000000,
        expensesTotal: 10000,
        lists: [
          ExpenseListRecordMapper.fromMap('test', {
            'name': 'قائمة تجريبية',
            'total': 10000,
            'createdAt': DateTime(2026, 9, 7),
          })
        ],
        operations: [
          MoneyOperation.fromMap('advance', {
            'title': 'سلفة مستلمة',
            'amount': 1000000,
            'type': 'credit',
            'date': DateTime(2026, 9, 7),
          })
        ],
        walletTransactions: const [],
      ),
      bottomNavigationBar: GlassNavigationDock(
        selectedIndex: 0,
        onSelected: (_) {},
        onAdd: () {},
      ),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final hero = tester.getRect(find.byKey(const ValueKey('dashboard-hero')));
    expect(hero.left, 0);
    expect(hero.width, 384);
    expect(hero.height.isFinite, isTrue);
    final balance =
        tester.getRect(find.byKey(const ValueKey('hero-fund-amount')));
    final actions =
        tester.getRect(find.byKey(const ValueKey('dashboard-actions')));
    final balances =
        tester.getRect(find.byKey(const ValueKey('dashboard-balances')));
    final recent = tester.getRect(find.text('آخر النشاطات'));
    final today = tester.getRect(find.text('دخل اليوم'));
    final insights = tester.getRect(find.text('اقتراحات ذكية'));
    expect(balance.top, greaterThan(24));
    expect(actions.top, greaterThan(balance.bottom));
    expect(actions.bottom, lessThan(hero.bottom));
    expect(balances.top, greaterThan(hero.bottom));
    expect(recent.top, greaterThan(balances.bottom));
    expect(today.top, greaterThan(recent.bottom));
    expect(today.top, greaterThan(balance.bottom));
    expect(insights.top, greaterThan(today.bottom));
    await capture(tester, 'home-384');
    final fundValue = find.byKey(const ValueKey('hero-fund-amount'));
    final walletValue = find.byKey(const ValueKey('hero-wallet-amount'));
    final walletText = tester.widget<Text>(walletValue).data;
    await tester.tap(find.byTooltip('إخفاء مبلغ الصندوق'));
    await tester.pump();
    expect(tester.widget<Text>(fundValue).data, '••••••');
    expect(tester.widget<Text>(walletValue).data, walletText);
    await tester.tap(find.byTooltip('إخفاء مبلغ المحفظة'));
    await tester.pump();
    expect(tester.widget<Text>(walletValue).data, '••••••');
    await tester.tap(find.byTooltip('إظهار مبلغ الصندوق'));
    await tester.pump();
    expect(tester.widget<Text>(fundValue).data, isNot('••••••'));
    expect(tester.widget<Text>(walletValue).data, '••••••');
    await tester.drag(
        find.byType(SingleChildScrollView).first, const Offset(0, -440));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('اقتراحات ذكية').hitTestable(), findsOneWidget);
  });
  testWidgets(
      'hero shortcuts navigate and narrow large text remains scrollable',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final navigation = _NavigationSpy();
    Get.put<HomeNavigationController>(navigation);
    addTearDown(() => Get.reset());
    await tester.pumpWidget(frame(
      const DashboardContent(
        profile: AppUserProfile(
            uid: 'test',
            name: 'محمد العامري',
            email: '',
            role: 'owner',
            accountIds: [],
            photoUrl: ''),
        account: null,
        walletBalance: 999999999999,
        fundBalance: -99999999999,
        expensesTotal: 999999999,
        lists: [],
        operations: [],
        walletTransactions: [],
      ),
      dark: true,
      scale: 1.6,
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final actions = find.byKey(const ValueKey('dashboard-actions'));
    for (final label in [
      'الميزانية',
      'السلف والديون',
      'التقارير',
      'العملاء',
      'الأهداف والتوفير',
      'حصالة مشتركة',
      'التحديات',
      'الملاحظات والمهام'
    ]) {
      final shortcut =
          find.descendant(of: actions, matching: find.bySemanticsLabel(label));
      await tester.ensureVisible(shortcut);
      await tester.tap(shortcut);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(navigation.budgetOpened, 1);
    expect(navigation.plannerOpened, [
      HomeFinanceTool.goals,
      HomeFinanceTool.savings,
      HomeFinanceTool.challenges,
      HomeFinanceTool.notes
    ]);
    expect(navigation.commitmentsOpened, 1);
    expect(navigation.clientsOpened, 1);
    expect(navigation.reportsOpened, 1);
    expect(find.byTooltip('حسابي'), findsNothing);
    expect(find.byTooltip('الإشعارات'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('hero-combined-balances')), findsOneWidget);
    await capture(tester, 'home-narrow-dark');
    await tester.drag(
        find.byType(SingleChildScrollView).first, const Offset(0, -480));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final dark in [true]) {
    testWidgets('wallet brand and shortcuts remain usable, dark=$dark',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(384, 824));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var exports = 0;
      var planning = 0;
      var commitments = 0;
      await tester.pumpWidget(frame(
          Scaffold(
            appBar: AppBar(title: const Text('المحفظة')),
            body: Column(children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: WalletBalanceCard(
                    balance: 1250000,
                    expensesTotal: 150000,
                    onPreviewPdf: () => exports++),
              ),
              WalletQuickFeatures(
                  onPlanning: () => planning++,
                  onCommitments: () => commitments++),
              const SizedBox(height: 20),
              const DefaultTabController(
                  length: 4,
                  child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: AppSegmentedTabBar(labels: [
                        'نظرة عامة',
                        'المشتريات',
                        'الحركات',
                        'التخطيط'
                      ]))),
            ]),
            bottomNavigationBar: GlassNavigationDock(
                selectedIndex: 2, onSelected: (_) {}, onAdd: () {}),
          ),
          dark: dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('تصدير PDF'));
      expect(exports, 1);
      await tester.tap(find.text('الميزانية'));
      expect(planning, 1);
      await tester.tap(find.text('الديون والأقساط'));
      expect(commitments, 1);
      await capture(tester, dark ? 'wallet-dark' : 'wallet-light');
    });
  }

  testWidgets('dark navigation supports larger text and rapid tab changes',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var selected = 0;
    await tester.pumpWidget(frame(
        StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: GlassNavigationDock(
              selectedIndex: selected,
              onSelected: (index) => setState(() => selected = index),
              onAdd: () {},
            ),
          ),
        ),
        dark: true,
        scale: 1.6));
    await tester.pumpAndSettle();
    for (final index in [1, 3, 2, 0, 3]) {
      await tester.tap(find.bySemanticsLabel(labels[index]));
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
    expect(selected, 3);
    await capture(tester, 'navigation-dark');
  });
}

class _NavigationSpy extends HomeNavigationController {
  final plannerOpened = <HomeFinanceTool>[];
  int reportsOpened = 0;
  int budgetOpened = 0;
  int commitmentsOpened = 0;
  int clientsOpened = 0;
  @override
  void openFinanceTool(HomeFinanceTool tool) {
    if (tool == HomeFinanceTool.budget) budgetOpened++;
    if ([
      HomeFinanceTool.goals,
      HomeFinanceTool.savings,
      HomeFinanceTool.challenges,
      HomeFinanceTool.notes
    ].contains(tool)) {
      plannerOpened.add(tool);
    }
  }

  @override
  void openCommitments() => commitmentsOpened++;
  @override
  void openClients() => clientsOpened++;
  @override
  void openReports() => reportsOpened++;
}
