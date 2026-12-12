import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/financial_commitment_models.dart';

double paymentMoney(double value) => (value * 100).round() / 100;

Map<String, dynamic> commitmentPaymentUpdate(Map<String, dynamic> data,
    {required bool isPlan, required CommitmentPayment payment}) {
  if (!payment.amount.isFinite || payment.amount <= 0) {
    throw Exception('أدخل مبلغًا صحيحًا أكبر من صفر');
  }
  final history = paymentsFrom(data);
  for (final existing in history) {
    if (existing.id == payment.id) {
      if (existing.amount != payment.amount || existing.date != payment.date) {
        throw Exception('سُجلت هذه الدفعة سابقًا؛ أعد فتح سجل التسديدات');
      }
      return {};
    }
  }
  final paid = isPlan
      ? InstallmentPlanRecord.fromMap('', data).scheduledPaidAmount
      : DebtRecord.fromMap('', data).scheduledPaidAmount;
  final remaining = isPlan
      ? InstallmentPlanRecord.fromMap('', data).remainingAmount
      : DebtRecord.fromMap('', data).remainingAmount;
  if (payment.amount > paymentMoney(remaining) + 0.000001) {
    throw Exception('المبلغ أكبر من المتبقي الحالي؛ أعد التحقق');
  }
  if (history.length >= 2000) {
    throw Exception('وصل سجل الدفعات إلى الحد الأقصى');
  }
  final update = <String, dynamic>{
    'paidBeforeHistory': data['paidBeforeHistory'] ?? paymentMoney(paid),
    'payments': [...history.map((p) => p.toMap()), payment.toMap()],
    'lastPaymentAt': Timestamp.fromDate(payment.date),
  };
  update['paidInstallments'] = _completed({...data, ...update}, isPlan);
  return update;
}

Map<String, dynamic> commitmentUndoUpdate(Map<String, dynamic> data,
    {required bool isPlan, required String paymentId}) {
  final history = paymentsFrom(data);
  if (history.isEmpty || history.last.id != paymentId) {
    throw Exception('تغير سجل الدفعات؛ أعد فتحه قبل التراجع');
  }
  history.removeLast();
  final update = <String, dynamic>{
    'payments': history.map((p) => p.toMap()).toList(),
    'lastPaymentAt':
        history.isEmpty ? null : Timestamp.fromDate(history.last.date),
  };
  update['paidInstallments'] = _completed({...data, ...update}, isPlan);
  return update;
}

int _completed(Map<String, dynamic> data, bool isPlan) => isPlan
    ? InstallmentPlanRecord.fromMap('', data).completedInstallments
    : DebtRecord.fromMap('', data).completedInstallments;
