import 'package:cloud_firestore/cloud_firestore.dart';

import 'domain_models.dart';

enum BudgetPeriod { weekly, monthly }

enum RecurringKind { income, expense }

enum RecurringFrequency { weekly, monthly, everyTwoMonths, yearly }

class BudgetPlanRecord {
  const BudgetPlanRecord(
      {required this.id,
      required this.amount,
      required this.period,
      required this.startsAt,
      required this.createdAt,
      this.category = 'الكل'});
  final String id;
  final double amount;
  final BudgetPeriod period;
  final DateTime startsAt;
  final DateTime createdAt;
  final String category;

  int get durationDays => period == BudgetPeriod.weekly ? 7 : 30;
  DateTime get endsAt => startsAt.add(Duration(days: durationDays));

  factory BudgetPlanRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final map = doc.data() ?? const <String, dynamic>{};
    return BudgetPlanRecord(
      id: doc.id,
      amount: numberFrom(map['amount']),
      period: map['period'] == 'weekly'
          ? BudgetPeriod.weekly
          : BudgetPeriod.monthly,
      startsAt: dateFrom(map['startsAt']),
      createdAt: dateFrom(map['createdAt']),
      category: map['category'] as String? ?? 'الكل',
    );
  }
}

class RecurringTransactionRecord {
  const RecurringTransactionRecord(
      {required this.id,
      required this.title,
      required this.amount,
      required this.kind,
      required this.frequency,
      required this.nextDate,
      required this.category,
      required this.active,
      required this.createdAt});
  final String id;
  final String title;
  final double amount;
  final RecurringKind kind;
  final RecurringFrequency frequency;
  final DateTime nextDate;
  final String category;
  final bool active;
  final DateTime createdAt;

  factory RecurringTransactionRecord.fromDoc(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final map = doc.data() ?? const <String, dynamic>{};
    return RecurringTransactionRecord(
      id: doc.id,
      title: map['title'] as String? ?? 'عملية دورية',
      amount: numberFrom(map['amount']),
      kind: map['kind'] == 'income'
          ? RecurringKind.income
          : RecurringKind.expense,
      frequency: RecurringFrequency.values.firstWhere(
          (value) => value.name == map['frequency'],
          orElse: () => RecurringFrequency.monthly),
      nextDate: dateFrom(map['nextDate']),
      category: map['category'] as String? ?? 'أخرى',
      active: map['active'] as bool? ?? true,
      createdAt: dateFrom(map['createdAt']),
    );
  }
}
