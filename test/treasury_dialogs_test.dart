import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/widgets/ui_kit.dart';
import 'package:sarfiyat_app/features/treasury/received_advance_dialog.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  Widget testApp(Widget child) => MaterialApp(
        scaffoldMessengerKey: appScaffoldMessengerKey,
        home: Scaffold(body: child),
      );

  testWidgets('received advance dialog returns validated formatted input',
      (tester) async {
    ReceivedAdvanceInput? result;

    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (context) => FilledButton(
            onPressed: () async {
              result = await showReceivedAdvanceInputDialog(context);
            },
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'محمد');
    await tester.enterText(find.byType(TextField).at(1), '1234567');

    expect(find.text('1,234,567'), findsOneWidget);

    await tester.tap(find.text('إضافة'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.source, 'محمد');
    expect(result!.amount, 1234567);
    expect(tester.takeException(), isNull);
  });

  testWidgets('transfer closes then shows success without overlay assertion',
      (tester) async {
    double? result;

    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (context) => FilledButton(
            onPressed: () async {
              result = await showTransferAmountDialog(context);
              if (result != null) showSuccess('تم ترحيل المبلغ');
            },
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '250000');
    await tester.tap(find.text('ترحيل'));
    await tester.pump(const Duration(milliseconds: 350));

    expect(result, 250000);
    expect(find.text('تم ترحيل المبلغ'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('dialogs can be cancelled and reopened safely', (tester) async {
    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (context) => FilledButton(
            onPressed: () => showTransferAmountDialog(context),
            child: const Text('open'),
          ),
        ),
      ),
    );

    for (var index = 0; index < 3; index++) {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
