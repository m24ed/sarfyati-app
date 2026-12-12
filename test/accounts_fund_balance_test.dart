import 'package:get/get.dart';
import 'package:sarfiyat_app/core/finance/shared_fund.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/controllers/session_controller.dart';
import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/data/local_database_service.dart';
import 'session_cache_test.dart' show MemoryCache;
import 'package:sarfiyat_app/features/accounts/accounts_fund_card.dart';
import 'package:sarfiyat_app/features/accounts/accounts_page.dart';

class _LiveFunds extends AppRepository {
  _LiveFunds()
      : super(firestore: FakeFirebaseFirestore(), auth: MockFirebaseAuth());

  @override
  Stream<List<FinancialAccount>> watchAccountDirectory(AppUserProfile profile,
          {bool completeOnly = false}) =>
      accountsFeed.stream;

  final accountsFeed = StreamController<List<FinancialAccount>>.broadcast();
  @override
  Stream<List<FinancialAccount>> watchAccounts(AppUserProfile profile,
          {bool archived = false}) =>
      accountsFeed.stream;
  final incoming = <String, StreamController<List<MoneyOperation>>>{};
  @override
  Stream<List<MoneyOperation>> watchTreasuryIncoming(String accountId) =>
      incoming
          .putIfAbsent(accountId, () => StreamController.broadcast(sync: true))
          .stream;

  Future<void> close() async {
    await accountsFeed.close();
    for (final controller in incoming.values) {
      await controller.close();
    }
  }
}

FinancialAccount _account(String id, {double expenses = 0}) => FinancialAccount(
    id: id,
    name: id,
    description: '',
    ownerUid: 'owner',
    ownerName: 'Owner',
    archived: false,
    totalExpenses: expenses,
    createdAt: DateTime(2026));

void main() {
  test('fund includes archived receipts and excludes other recipients',
      () async {
    addTearDown(Get.reset);
    Get.put<LocalDatabaseService>(MemoryCache());
    final db = FakeFirebaseFirestore();
    final repository = AppRepository(
        firestore: db,
        auth:
            MockFirebaseAuth(mockUser: MockUser(uid: 'owner'), signedIn: true));
    const profile = AppUserProfile(
        uid: 'owner',
        name: '',
        email: '',
        role: 'owner',
        accountIds: ['a', 'b', 'a', 'deleted']);
    for (final id in ['a', 'b']) {
      await db.doc('accounts/$id').set({
        'ownerUid': 'owner',
        'archived': id == 'b',
        'createdAt': DateTime(2026)
      });
      await db.doc('accounts/$id/advances/income').set({
        'clientUid': 'owner',
        'direction': 'received',
        'amount': id == 'a' ? 75 : 25,
        'date': DateTime(2026)
      });
      await db
          .doc('accounts/$id/advances/other')
          .set({'clientUid': 'other', 'direction': 'granted', 'amount': 900});
    }
    final totals = <double>[];
    final received = Completer<SharedFund>();
    final updated = Completer<void>();
    final deleted = Completer<void>();
    final subscription = watchSharedFund(
      repository.watchAccountDirectory(profile, completeOnly: true),
      repository.watchTreasuryIncoming,
    ).listen((fund) {
      totals.add(fund.total);
      if (!received.isCompleted) received.complete(fund);
      if (fund.total == 125 && !updated.isCompleted) updated.complete();
      if (fund.total == 50 && !deleted.isCompleted) deleted.complete();
    });
    const timeout = Duration(seconds: 4);
    addTearDown(() => subscription.cancel().timeout(timeout));
    final first = await received.future.timeout(timeout);
    expect(first.total, 100);
    expect(first.incoming.map((item) => item.accountId),
        unorderedEquals(['a', 'b']));
    await db.doc('accounts/b/advances/income').update({'amount': 50});
    await updated.future.timeout(timeout);
    await db.doc('accounts/a/advances/income').delete();
    await deleted.future.timeout(timeout);
    expect(totals, [100, 125, 50]);
  });

  testWidgets('mobile fund stays pinned with empty and scrollable accounts',
      (tester) async {
    await initializeDateFormatting('ar');
    SharedPreferences.setMockInitialValues({});
    final repo = _LiveFunds();
    Get.put<AppRepository>(repo);
    final session =
        Get.put(SessionController(await SharedPreferences.getInstance()));
    session.profile.value = const AppUserProfile(
        uid: 'reader',
        name: 'Reader',
        email: '',
        role: 'client',
        accountIds: []);
    addTearDown(repo.close);
    addTearDown(Get.reset);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const GetMaterialApp(home: AccountsPage()));
    repo.accountsFeed.add([]);
    await tester.pumpAndSettle();
    expect(
        tester.widget<AccountsFundCard>(find.byType(AccountsFundCard)).onOpen,
        isNull);
    expect(find.text('إضافة حساب جديد'), findsNothing);
    await tester.tap(find.byTooltip('إضافة حساب جديد'));
    await tester.pumpAndSettle();
    expect(find.text('حساب مالي جديد'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();
    repo.accountsFeed.add(List.generate(20, (i) => _account('account$i')));
    await tester.pumpAndSettle();
    final position = tester.getTopLeft(find.text('الصندوق المالي'));
    await tester.drag(find.byType(ListView), const Offset(0, -650));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('الصندوق المالي')), position);
    expect(find.byKey(const ValueKey('account0')).hitTestable(), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('mobile fund and expenses both follow selection', (tester) async {
    final repo = _LiveFunds();
    addTearDown(repo.close);

    final first = _account('a', expenses: 60);
    final second = _account('b', expenses: 150);
    Future<void> open(FinancialAccount account) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: AccountsFinanceOverview(
              compact: true,
              account: account,
              currentUserUid: 'owner',
              fund: watchAccountFund(account, Stream.value(<TreasuryRecord>[]),
                  repo.watchTreasuryIncoming),
              onOpenFund: () {}),
        ),
      ));
      await tester.pumpAndSettle();
    }

    AccountsFundCard card() =>
        tester.widget<AccountsFundCard>(find.byType(AccountsFundCard));
    void income(String id, double amount) => repo.incoming[id]!.add([
          MoneyOperation(
              id: 'same-doc-id',
              title: 'Advance',
              amount: amount,
              type: 'credit',
              date: DateTime(2026),
              source: 'advance')
        ]);

    await open(first);
    repo.accountsFeed.add([first, second, first]);
    await tester.pumpAndSettle();
    income('a', 80);
    await tester.pumpAndSettle();
    expect(card().balance, 80);
    expect(card().remaining, 20);
    await open(second);
    expect(card().balance, isNull);
    income('b', 20);
    await tester.pumpAndSettle();
    expect(card().balance, 20);
    expect(card().remaining, -130);
    final negative = tester.widget<Text>(find.text('-130 د.ع'));
    expect(negative.style?.color, AppColors.dangerLight);
    expect(negative.textDirection, TextDirection.ltr);
    final red = find.byWidgetPredicate((widget) {
      if (widget is! DecoratedBox || widget.decoration is! BoxDecoration) {
        return false;
      }
      final gradient = (widget.decoration as BoxDecoration).gradient;
      return gradient?.colors.contains(const Color(0xFF651C29)) == true;
    });
    expect(red, findsOneWidget);
    await tester.tap(find.byTooltip('إخفاء الرصيد'));
    await tester.pumpAndSettle();
    expect(red, findsNothing);
    expect(find.text('-130 د.ع'), findsNothing);
    await tester.tap(find.byTooltip('إظهار الرصيد'));
    await tester.pumpAndSettle();
    income('a', 130);
    await tester.pumpAndSettle();
    expect(card().balance, 20);
    income('b', 150);
    await tester.pumpAndSettle();
    expect(card().balance, 150);
    expect(card().remaining, 0);
    expect(red, findsNothing);
    repo.incoming['a']!.add([]);
    income('b', 20);
    await tester.pumpAndSettle();
    expect(card().balance, 20);
    expect(card().remaining, -130);
    await tester.pumpWidget(const SizedBox());
  });
}
