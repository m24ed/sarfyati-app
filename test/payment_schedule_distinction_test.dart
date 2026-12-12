import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/models/financial_commitment_models.dart';
import 'package:sarfiyat_app/core/utils/commitment_payments.dart';
import 'package:sarfiyat_app/features/commitments/financial_commitments_pages.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  testWidgets('100k payment against 50k schedule is one real payment',
      (tester) async {
    final data = <String, dynamic>{
      'amount': 600000.0,
      'durationMonths': 12,
      'intervalMonths': 1,
      'paidInstallments': 0,
      'paidBeforeHistory': 0.0,
      'startDate': DateTime(2026),
      'createdAt': DateTime(2026)
    };
    final updated = {
      ...data,
      ...commitmentPaymentUpdate(data,
          isPlan: false,
          payment: CommitmentPayment(
              id: 'one', amount: 100000, date: DateTime(2026, 9, 19)))
    };
    final record = DebtRecord.fromMap('d', updated);
    expect(record.installmentAmount, 50000);
    expect(record.paidAmount, 100000);
    expect(record.remainingAmount, 500000);
    expect(record.payments.length, 1);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: CommitmentCard(
                    title: 'دين',
                    subtitle: 'دين عليّ',
                    icon: Icons.wallet,
                    remaining: record.remainingAmount,
                    paidAmount: record.paidAmount,
                    payments: record.payments,
                    payment: record.installmentAmount,
                    paidCount: record.completedInstallments,
                    totalCount: record.installmentCount,
                    nextDueDate: record.nextDueDate,
                    notes: '',
                    onPay: () {},
                    onUndo: () {},
                    onEdit: () {},
                    onDelete: () {})))));
    expect(find.text('عمليات تسديد مسجلة: 1'), findsOneWidget);
    expect(find.textContaining('قسط مكتمل'), findsNothing);
    expect(find.text('المسدد: 100,000 د.ع'), findsOneWidget);
    expect(find.textContaining('الموعد التقديري حسب الخطة'), findsNothing);
    await tester.tap(find.text('الجدول التقديري'));
    await tester.pumpAndSettle();
    expect(find.textContaining('قيمة الواحدة 50,000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
