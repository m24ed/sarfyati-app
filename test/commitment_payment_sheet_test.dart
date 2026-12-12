import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/models/financial_commitment_models.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/core/widgets/ui_kit.dart';
import 'package:sarfiyat_app/features/commitments/commitment_payment_sheet.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  Future<void> open(WidgetTester tester,
      Future<void> Function(CommitmentPayment) save) async {
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () => showAppBottomSheet<bool>(
                        context: context,
                        builder: (_) => CommitmentPaymentSheet(
                            title: 'دين',
                            remaining: 500,
                            paymentId: 'request',
                            onSave: save)),
                    child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'requires actual amount, rejects overpayment, blocks double submission',
      (tester) async {
    final done = Completer<void>();
    final saves = <CommitmentPayment>[];
    await open(tester, (p) {
      saves.add(p);
      return done.future;
    });
    await tester.tap(find.text('تأكيد التسديد'));
    await tester.pumpAndSettle();
    expect(find.text('أدخل مبلغًا أكبر من صفر'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '501');
    await tester.tap(find.text('تأكيد التسديد'));
    await tester.pumpAndSettle();
    expect(find.text('المبلغ أكبر من المتبقي'), findsOneWidget);
    expect(saves, isEmpty);
    await tester.enterText(find.byType(TextFormField), '125.50');
    await tester.tap(find.text('تاريخ التسديد'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('1').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد التسديد'));
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    expect(saves.single.amount, 125.5);
    expect(saves.single.date,
        DateTime(DateTime.now().year, DateTime.now().month, 1));
    done.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CommitmentPaymentSheet), findsNothing);
  });
  testWidgets('failure retains entered amount and cancellation never writes',
      (tester) async {
    var writes = 0;
    await open(tester, (_) async {
      writes++;
      throw Exception('غير متصل');
    });
    await tester.enterText(find.byType(TextFormField), '25');
    await tester.tap(find.text('تأكيد التسديد'));
    await tester.pumpAndSettle();
    expect(find.textContaining('غير متصل'), findsOneWidget);
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        '25');
    expect(writes, 1);
    Navigator.of(tester.element(find.byType(CommitmentPaymentSheet))).pop();
    await tester.pumpAndSettle();
    expect(writes, 1);
  });
}
