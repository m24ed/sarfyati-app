import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/features/accounts/accounts_fund_card.dart';

void main() {
  for (final width in [320.0, 390.0]) {
    testWidgets('fund card fits $width and preserves actions and privacy',
        (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var opened = 0;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
            body: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(
                size: Size(width, 844),
                textScaler: const TextScaler.linear(1.3)),
            child: Padding(
                padding: const EdgeInsets.all(14),
                child: AccountsFundCard(
                    compact: true,
                    accountName: 'حساب المصروفات المالية',
                    balance: 1000000,
                    expenses: 700000,
                    remaining: 300000,
                    onOpen: () => opened++)),
          ),
        )),
      ));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('1,000,000'), findsOneWidget);
      final levels = ['1,000,000', '700,000', '300,000']
          .map((n) => tester.getCenter(find.textContaining(n)).dy)
          .toList();
      expect(
          levels.reduce((a, b) => a > b ? a : b) -
              levels.reduce((a, b) => a < b ? a : b),
          lessThan(4));
      await tester.tap(find.byTooltip('إخفاء الرصيد'));
      await tester.pump();
      expect(find.textContaining('1,000,000'), findsNothing);
      expect(find.text('••••••'), findsNWidgets(3));
      expect(find.text('فتح الصندوق'), findsNothing);
      expect(find.text('سجل العمليات'), findsNothing);
      await tester.tap(find.text('الصندوق المالي'));
      expect(opened, 1);
    });
  }
}
