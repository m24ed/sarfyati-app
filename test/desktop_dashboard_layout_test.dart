import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sarfiyat_app/core/controllers/session_controller.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/core/utils/formatters.dart';
import 'package:sarfiyat_app/core/widgets/desktop_motion.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/accounts/accounts_fund_card.dart';
import 'package:sarfiyat_app/features/accounts/desktop_financial_account_card.dart';
import 'package:sarfiyat_app/features/desktop_dashboard/activity_journal.dart';
import 'package:sarfiyat_app/features/desktop_dashboard/dashboard_activity.dart';
import 'package:sarfiyat_app/features/desktop_dashboard/dashboard_overview.dart';
import 'package:sarfiyat_app/features/desktop_dashboard/dashboard_period.dart';
import 'package:sarfiyat_app/features/desktop_dashboard/desktop_navigation.dart';
import 'package:sarfiyat_app/features/desktop_dashboard/desktop_workspaces.dart';

void main() {
  setUpAll(initializeDateFormatting);
  final now = DateTime.now();
  final account = FinancialAccount(
      id: 'a',
      name: 'حساب المشروع',
      description: '',
      ownerUid: 'alice',
      archived: false,
      totalExpenses: 0,
      createdAt: now);
  final snapshot = DashboardSnapshot(
      accounts: [
        (
          account: account,
          fund: 2700.0,
          operations: [
            MoneyOperation(
                id: 'same',
                title: 'تحويل',
                amount: 200,
                type: 'transfer',
                date: now,
                source: 'الصندوق'),
            MoneyOperation(
                id: 'out',
                title: 'مشتريات',
                amount: 75,
                type: 'debit',
                date: now,
                source: 'المواد'),
          ]
        )
      ],
      walletBalance: 101,
      wallet: [
        WalletTransactionRecord(
            id: 'wallet',
            title: 'إلى المحفظة',
            amount: 200,
            type: 'transfer_from_treasury',
            date: now,
            source: 'الصندوق',
            accountId: 'a',
            relatedOperationId: 'same'),
        for (var i = 0; i < 26; i++)
          WalletTransactionRecord(
              id: 'w$i',
              title: 'إيداع رقم $i',
              amount: 10,
              type: 'deposit',
              date: now.subtract(Duration(days: i)),
              source: 'راتب'),
      ],
      debts: [],
      plans: [],
      jars: [],
      uid: 'alice');

  Widget screen(Widget child) => MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData.dark(),
      home: Scaffold(body: SingleChildScrollView(child: child)));
  test(
      'linked legs retain one transfer in the journal and never inflate cash flow',
      () {
    final activity =
        PeriodActivity(snapshot.entries, DashboardPeriod.week, now);
    expect(snapshot.walletEntries.length, 27);
    expect(snapshot.entries.length, 28);
    expect(activity.incoming, 70);
    expect(activity.outgoing, 75);
    expect(activity.net, -5);
    expect(activity.counts[ActivityKind.transfer], 1);
  });
  for (final width in [420.0, 900.0, 1180.0, 1600.0]) {
    testWidgets('desktop overview fits a $width window and changes time range',
        (tester) async {
      await tester.view.resetPhysicalSizeAfterTest(width, 850);
      await tester.pumpWidget(
          screen(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            height: 700,
            child: DesktopNavigation(
                section: DesktopSection.overview,
                onSelect: (_) {},
                expanded: false)),
        Expanded(
            child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: DashboardOverview(snapshot,
              onJournal: () {},
              fundPanel: const AccountsFundCard(
                desktop: true,
                accountName: 'حساب المشروع',
                balance: 4500,
                expenses: 1800,
                remaining: 2700,
                onOpen: null,
              )),
        )),
      ])));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(AccountsFundCard), findsOneWidget);
      final walletOrigin = tester.getTopLeft(find.text('المحفظة الشخصية'));
      final flowOrigin = tester.getTopLeft(find.text('التدفق النقدي'));
      if (width >= 1180) {
        expect(walletOrigin.dx, lessThan(flowOrigin.dx));
      } else {
        expect(walletOrigin.dy, lessThan(flowOrigin.dy));
      }
      await tester.tap(find.text('أسبوع'));
      await tester.pumpAndSettle();
      expect(find.text('70 د.ع'), findsOneWidget);
      final plot = find.byType(LineChart).last;
      await tester.ensureVisible(plot);
      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await pointer.addPointer(location: tester.getCenter(plot));
      await pointer.moveTo(tester.getCenter(plot) + const Offset(8, 0));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await pointer.removePointer();
    });
  }
  for (final width in [320.0, 1600.0]) {
    testWidgets(
        'financial cards adapt at $width, with one fund and live owner totals',
        (tester) async {
      await tester.view.resetPhysicalSizeAfterTest(width, 850);
      final repository = Get.put<AppRepository>(_AccountMetricsRepository())
          as _AccountMetricsRepository;
      SharedPreferences.setMockInitialValues({});
      final session = SessionController(await SharedPreferences.getInstance());
      addTearDown(Get.reset);
      addTearDown(repository.close);
      final linked = FinancialAccount(
        id: 'linked',
        name: 'حساب مشترك',
        description: '',
        ownerUid: 'bob',
        ownerName: 'صاحب المشروع',
        archived: false,
        totalExpenses: 987654,
        createdAt: now,
      );
      final archived = FinancialAccount(
        id: 'archive',
        name: 'حساب الأرشيف',
        description: '',
        ownerUid: 'alice',
        archived: true,
        totalExpenses: 0,
        createdAt: now,
      );
      session.profile.value = const AppUserProfile(
          uid: 'alice',
          name: 'Alice',
          email: '',
          role: 'owner',
          accountIds: []);
      repository.directory = [account, archived, linked];
      session.chooseAccount(archived);
      final data = DashboardSnapshot(
        accounts: [
          ...snapshot.accounts,
          (account: archived, fund: 800.0, operations: []),
          (account: linked, fund: 325.0, operations: []),
        ],
        walletBalance: 0,
        wallet: [],
        debts: [],
        plans: [],
        jars: [],
        uid: 'alice',
      );
      await tester.pumpWidget(screen(
        DesktopWorkspace(DesktopSection.accounts, data, session: session),
      ));
      await tester.pumpAndSettle();
      final cards = find.byType(DesktopFinancialAccountCard);
      final fundFinder = find.byType(AccountsFundCard);
      expect(fundFinder, findsOneWidget);
      AccountsFundCard fund() => tester.widget<AccountsFundCard>(fundFinder);
      expect(fund().accountName, account.name);
      expect(fund().balance, 100);
      expect(fund().remaining, 100);
      expect(find.text('فتح الصندوق  ‹'), findsOneWidget);
      expect(cards, findsNWidgets(3));
      final first = tester.getRect(cards.first);
      final last = tester.getRect(cards.last);
      if (width == 320) {
        expect(first.left, last.left);
        expect(first.bottom, lessThan(last.top));
      } else {
        expect(first.top, last.top);
        expect(first.left, isNot(last.left));
      }
      expect(find.text('مؤرشف'), findsOneWidget);
      expect(find.textContaining(formatDate(now)), findsNWidgets(3));
      expect(find.text('مجموع المصاريف'), findsNWidgets(2));
      expect(find.text('السلف الموزعة'), findsNWidgets(2));
      expect(find.text('المتبقي لدى العملاء'), findsNWidgets(2));
      expect(find.text(formatAmount(linked.totalExpenses)), findsNothing);
      expect(find.text('صاحب المشروع'), findsOneWidget);
      expect(repository.summaryStreams.keys, unorderedEquals(['a', 'archive']));

      repository.publish(account, remaining: 140);
      await tester.pumpAndSettle();
      expect(find.text(formatAmount(340)), findsOneWidget);
      expect(find.text(formatAmount(140)), findsOneWidget);
      repository.publish(account, remaining: -20);
      await tester.pumpAndSettle();
      expect(find.text(formatAmount(-20)), findsOneWidget);

      session.chooseAccount(linked);
      await tester.pumpAndSettle();
      expect(find.byType(AccountsFundCard), findsOneWidget);
      expect(fund().accountName, linked.name);
      expect(fund().balance, 100);
      expect(fund().expenses, isNull);
      expect(fund().remaining, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets('section entrance respects the reduced motion setting',
      (tester) async {
    Widget section(bool reduceMotion) => screen(MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: const DesktopSectionEntrance(child: Text('القسم')),
        ));
    final opacity = find.descendant(
        of: find.byType(DesktopSectionEntrance),
        matching: find.byType(Opacity));
    await tester.pumpWidget(section(false));
    expect(tester.widget<Opacity>(opacity).opacity, lessThan(1));
    await tester.pumpAndSettle();
    expect(tester.widget<Opacity>(opacity).opacity, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(section(true));
    expect(tester.widget<Opacity>(opacity).opacity, 1);
  });
  testWidgets('navigation rail resizes smoothly in both directions',
      (tester) async {
    await tester.view.resetPhysicalSizeAfterTest(704, 850);
    var expanded = false;
    await tester.pumpWidget(screen(
      SizedBox(
        height: 700,
        child: Row(children: [
          StatefulBuilder(
            builder: (context, update) => DesktopNavigation(
              section: DesktopSection.accounts,
              onSelect: (_) {},
              onToggle: () => update(() => expanded = !expanded),
              expanded: expanded,
            ),
          ),
          const Expanded(child: SizedBox()),
        ]),
      ),
    ));
    final rail = find.byType(DesktopNavigation);
    expect(tester.getSize(rail).width, 62);
    await tester.tap(find.byTooltip('توسيع القائمة الجانبية'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 48));
    expect(tester.getSize(rail).width, inExclusiveRange(62, 202));
    await tester.pumpAndSettle();
    expect(tester.getSize(rail).width, 202);
    await tester.tap(find.byTooltip('طي القائمة الجانبية'));
    await tester.pumpAndSettle();
    expect(tester.getSize(rail).width, 62);
    expect(tester.takeException(), isNull);
  });
  testWidgets('journal pages past the first 20 and searches the entire history',
      (tester) async {
    await tester.view.resetPhysicalSizeAfterTest(1180, 850);
    await tester.pumpWidget(screen(ActivityJournal(snapshot.entries)));
    await tester.ensureVisible(find.byTooltip('الصفحة التالية'));
    await tester.tap(find.byTooltip('الصفحة التالية'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'إيداع رقم 25');
    await tester.pumpAndSettle();
    expect(find.text('1 عملية'), findsOneWidget);
    expect(find.text('1 / 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _AccountMetricsRepository extends AppRepository {
  _AccountMetricsRepository()
      : super(
          firestore: FakeFirebaseFirestore(),
          auth: MockFirebaseAuth(
              signedIn: true, mockUser: MockUser(uid: 'alice')),
        );

  late List<FinancialAccount> directory;
  @override
  Stream<List<FinancialAccount>> watchAccountDirectory(AppUserProfile profile,
          {bool completeOnly = false}) =>
      Stream.value(directory);

  final summaryStreams =
      <String, StreamController<List<ClientAccountSummary>>>{};

  @override
  Stream<List<ClientAccountSummary>> watchAccountClientSummaries(
          FinancialAccount account) =>
      summaryStreams.putIfAbsent(account.id, StreamController.broadcast).stream;

  @override
  Stream<List<MoneyOperation>> watchTreasuryIncoming(String accountId) =>
      Stream.value([
        MoneyOperation(
          id: 'income',
          title: 'سلفة',
          amount: accountId == 'a' ? 70 : 15,
          type: 'credit',
          date: DateTime(2026),
          source: '',
        ),
      ]);

  void publish(FinancialAccount account, {required double remaining}) {
    summaryStreams[account.id]!.add([
      ClientAccountSummary(
        account: account,
        client: const ClientRecord(
            id: 'client', name: 'عميل', email: '', uid: null, isVirtual: true),
        advancesCount: 1,
        advancesTotal: 340,
        expensesTotal: 340 - remaining,
        remainingBalance: remaining,
        listsCount: 1,
      ),
    ]);
  }

  Future<void> close() async {
    for (final controller in summaryStreams.values) {
      await controller.close();
    }
  }
}

extension on TestFlutterView {
  Future<void> resetPhysicalSizeAfterTest(double width, double height) async {
    devicePixelRatio = 1;
    physicalSize = Size(width, height);
    addTearDown(resetPhysicalSize);
    addTearDown(resetDevicePixelRatio);
  }
}
