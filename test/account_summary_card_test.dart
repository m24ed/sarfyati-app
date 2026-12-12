import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/features/accounts/accounts_page.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  FinancialAccount account() => FinancialAccount(
        id: 'account-1',
        name: 'حساب المنزل',
        description: '',
        ownerUid: 'owner-1',
        ownerName: 'محمد العامري',
        archived: false,
        totalExpenses: 1250000,
        createdAt: DateTime(2026, 7, 14),
      );

  Widget cardFor(String uid, {bool archived = false}) => MaterialApp(
        home: Scaffold(
          body: AccountSummaryCard(
            compact: true,
            account: account(),
            currentUserUid: uid,
            archived: archived,
            onTap: () {},
            onAction: (_) {},
          ),
        ),
      );

  testWidgets('account owner sees expenses and can hide them', (tester) async {
    await tester.pumpWidget(cardFor('owner-1'));

    expect(find.text('حساب المنزل'), findsOneWidget);
    expect(find.text('مجموع المصاريف'), findsOneWidget);
    expect(find.textContaining('1,250,000'), findsOneWidget);
    expect(find.byIcon(SolarIconsOutline.eye), findsOneWidget);
    expect(find.byType(PopupMenuButton<String>), findsOneWidget);
    expect(find.text('منشئ الحساب'), findsNothing);

    await tester.tap(find.byIcon(SolarIconsOutline.eye));
    await tester.pumpAndSettle();

    expect(find.text('••••••'), findsOneWidget);
    expect(find.textContaining('1,250,000'), findsNothing);
  });

  testWidgets('linked client sees creator identity without financial total',
      (tester) async {
    await tester.pumpWidget(cardFor('client-1'));

    expect(find.text('حساب المنزل'), findsOneWidget);
    expect(find.textContaining('تاريخ الإنشاء'), findsOneWidget);
    expect(find.text('منشئ الحساب'), findsOneWidget);
    expect(find.text('محمد العامري'), findsOneWidget);
    expect(find.text('مجموع المصاريف'), findsNothing);
    expect(find.textContaining('1,250,000'), findsNothing);
    expect(find.byIcon(SolarIconsOutline.eye), findsNothing);
    expect(find.byType(PopupMenuButton<String>), findsNothing);
  });

  testWidgets('empty accounts screen keeps create action available at bottom',
      (tester) async {
    var createCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountsListContent(
            accounts: const [],
            currentUserUid: 'owner-1',
            onCreate: () => createCalls++,
            onOpenAccount: (_) {},
            onAccountAction: (_, __) {},
          ),
        ),
      ),
    );

    expect(find.text('إضافة حساب جديد'), findsOneWidget);
    await tester.tap(find.text('إضافة حساب جديد'));
    expect(createCalls, 1);
  });
}
