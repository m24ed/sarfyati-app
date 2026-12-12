import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/features/treasury/treasury_overview.dart';

void main() {
  testWidgets('treasury overview keeps all balances, privacy and actions',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
            body: SizedBox(
          width: 300,
          child: TreasuryOverview(
              balance: 500000, received: 900000, granted: 400000),
        ))));
    expect(find.textContaining('500,000'), findsOneWidget);
    expect(find.textContaining('900,000'), findsOneWidget);
    expect(find.textContaining('400,000'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('إضافة سلفة'), findsNothing);
    expect(find.text('ترحيل'), findsNothing);
    await tester.tap(find.byTooltip('إخفاء الرصيد'));
    await tester.pump();
    expect(find.text('••••••'), findsNWidgets(3));
  });
}
