import 'package:cloud_firestore/cloud_firestore.dart';

import 'domain_models.dart';

class CommitmentPayment {
  const CommitmentPayment(
      {required this.id, required this.amount, required this.date});
  final String id;
  final double amount;
  final DateTime date;
  Map<String, dynamic> toMap() =>
      {'id': id, 'amount': amount, 'date': Timestamp.fromDate(date)};
  factory CommitmentPayment.fromMap(Map<String, dynamic> map) =>
      CommitmentPayment(
          id: map['id'] as String,
          amount: numberFrom(map['amount']),
          date: dateFrom(map['date']));
}

List<CommitmentPayment> paymentsFrom(Map<String, dynamic> map) =>
    (map['payments'] as List? ?? [])
        .map((p) =>
            CommitmentPayment.fromMap(Map<String, dynamic>.from(p as Map)))
        .toList();

enum DebtDirection { owedToMe, iOwe }

DateTime addCalendarMonths(DateTime date, int months) {
  final targetMonth = date.month - 1 + months;
  final year = date.year + targetMonth ~/ 12;
  final month = targetMonth % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  final day = date.day > lastDay ? lastDay : date.day;
  return DateTime(year, month, day);
}

class DebtRecord {
  const DebtRecord({
    required this.id,
    required this.partyName,
    required this.amount,
    required this.direction,
    required this.startDate,
    required this.durationMonths,
    required this.intervalMonths,
    required this.paidInstallments,
    required this.createdAt,
    this.notes = '',
    this.paidBeforeHistory,
    this.payments = const [],
    this.isAdvance = false,
  });

  final String id;
  final String partyName;
  final double amount;
  final DebtDirection direction;
  final DateTime startDate;
  final int durationMonths;
  final int intervalMonths;
  final int paidInstallments;
  final DateTime createdAt;
  final String notes;
  final double? paidBeforeHistory;
  final List<CommitmentPayment> payments;
  final bool isAdvance;

  int get installmentCount => (durationMonths / intervalMonths).ceil();
  int get completedInstallments => paidBeforeHistory == null
      ? paidInstallments.clamp(0, installmentCount)
      : (installmentAmount <= 0
              ? 0
              : ((scheduledPaidAmount + 0.000001) / installmentAmount).floor())
          .clamp(0, installmentCount);
  double get installmentAmount => amount / installmentCount;
  double get scheduledPaidAmount => paidBeforeHistory == null
      ? (installmentAmount * paidInstallments.clamp(0, installmentCount))
          .clamp(0, amount)
      : paidBeforeHistory! +
          payments.fold<double>(0, (total, p) => total + p.amount);
  double get paidAmount => scheduledPaidAmount.clamp(0, amount);
  double get remainingAmount => (amount - paidAmount).clamp(0, amount);
  bool get isCompleted => remainingAmount <= 0.000001;
  DateTime? get nextDueDate => isCompleted
      ? null
      : addCalendarMonths(startDate, completedInstallments * intervalMonths);

  factory DebtRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      DebtRecord.fromMap(doc.id, doc.data() ?? const <String, dynamic>{});

  factory DebtRecord.fromMap(String id, Map<String, dynamic> map) => DebtRecord(
        id: id,
        partyName: map['partyName'] as String? ?? 'شخص',
        amount: numberFrom(map['amount']),
        direction: map['direction'] == 'iOwe'
            ? DebtDirection.iOwe
            : DebtDirection.owedToMe,
        startDate: dateFrom(map['startDate']),
        durationMonths: (map['durationMonths'] as num?)?.toInt() ?? 12,
        intervalMonths: (map['intervalMonths'] as num?)?.toInt() ?? 1,
        paidInstallments: (map['paidInstallments'] as num?)?.toInt() ?? 0,
        createdAt: dateFrom(map['createdAt']),
        notes: map['notes'] as String? ?? '',
        paidBeforeHistory: (map['paidBeforeHistory'] as num?)?.toDouble(),
        payments: paymentsFrom(map),
        isAdvance: map['type'] == 'advance',
      );
}

class InstallmentPlanRecord {
  const InstallmentPlanRecord({
    required this.id,
    required this.itemName,
    required this.merchantName,
    required this.totalAmount,
    required this.downPayment,
    required this.startDate,
    required this.durationMonths,
    required this.intervalMonths,
    required this.paidInstallments,
    required this.createdAt,
    this.notes = '',
    this.paidBeforeHistory,
    this.payments = const [],
  });

  final String id;
  final String itemName;
  final String merchantName;
  final double totalAmount;
  final double downPayment;
  final DateTime startDate;
  final int durationMonths;
  final int intervalMonths;
  final int paidInstallments;
  final DateTime createdAt;
  final String notes;
  final double? paidBeforeHistory;
  final List<CommitmentPayment> payments;

  int get installmentCount => (durationMonths / intervalMonths).ceil();
  int get completedInstallments => paidBeforeHistory == null
      ? paidInstallments.clamp(0, installmentCount)
      : (installmentAmount <= 0
              ? 0
              : ((scheduledPaidAmount + 0.000001) / installmentAmount).floor())
          .clamp(0, installmentCount);
  double get financedAmount =>
      (totalAmount - downPayment).clamp(0, totalAmount);
  double get installmentAmount => financedAmount / installmentCount;
  double get scheduledPaidAmount => paidBeforeHistory == null
      ? (installmentAmount * paidInstallments.clamp(0, installmentCount))
          .clamp(0, financedAmount)
      : paidBeforeHistory! +
          payments.fold<double>(0, (total, p) => total + p.amount);
  double get paidAmount =>
      (downPayment + scheduledPaidAmount).clamp(0, totalAmount);
  double get remainingAmount =>
      (totalAmount - paidAmount).clamp(0, totalAmount);
  bool get isCompleted => remainingAmount <= 0.000001;
  DateTime? get nextDueDate => isCompleted
      ? null
      : addCalendarMonths(startDate, completedInstallments * intervalMonths);

  factory InstallmentPlanRecord.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) =>
      InstallmentPlanRecord.fromMap(
        doc.id,
        doc.data() ?? const <String, dynamic>{},
      );

  factory InstallmentPlanRecord.fromMap(
    String id,
    Map<String, dynamic> map,
  ) =>
      InstallmentPlanRecord(
        id: id,
        itemName: map['itemName'] as String? ?? 'مشتريات بالتقسيط',
        merchantName: map['merchantName'] as String? ?? '',
        totalAmount: numberFrom(map['totalAmount']),
        downPayment: numberFrom(map['downPayment']),
        startDate: dateFrom(map['startDate']),
        durationMonths: (map['durationMonths'] as num?)?.toInt() ?? 12,
        intervalMonths: (map['intervalMonths'] as num?)?.toInt() ?? 1,
        paidInstallments: (map['paidInstallments'] as num?)?.toInt() ?? 0,
        createdAt: dateFrom(map['createdAt']),
        notes: map['notes'] as String? ?? '',
        paidBeforeHistory: (map['paidBeforeHistory'] as num?)?.toDouble(),
        payments: paymentsFrom(map),
      );
}
