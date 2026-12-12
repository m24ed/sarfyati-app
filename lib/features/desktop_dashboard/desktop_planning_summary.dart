import 'package:flutter/material.dart';
import 'package:rxdart/rxdart.dart';
import '../../core/models/finance_planning_models.dart';
import '../../core/models/personal_planner.dart';
import '../../core/utils/formatters.dart';
import '../../data/app_repository.dart';
import 'dashboard_style.dart';

typedef _PlanningData = ({
  List<BudgetPlanRecord> budgets,
  List<RecurringTransactionRecord> recurring,
  List<PlannerItem> planner
});

class DesktopPlanningSummary extends StatefulWidget {
  const DesktopPlanningSummary(this.repository, {super.key});
  final AppRepository repository;
  @override
  State<DesktopPlanningSummary> createState() => _DesktopPlanningSummaryState();
}

class _DesktopPlanningSummaryState extends State<DesktopPlanningSummary> {
  late final stream = Rx.combineLatest3(
      widget.repository.watchBudgetPlans(),
      widget.repository.watchRecurringTransactions(),
      widget.repository.watchPlanner(widget.repository.uid),
      (budgets, recurring, planner) =>
          (budgets: budgets, recurring: recurring, planner: planner));
  @override
  Widget build(BuildContext context) => StreamBuilder<_PlanningData>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const DeskPanel(child: Text('تعذر تحميل إحصاءات التخطيط'));
        }
        final data = snapshot.data;
        if (data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final now = DateTime.now();
        final budgets = data.budgets
            .where((b) => !now.isBefore(b.startsAt) && now.isBefore(b.endsAt));
        final recurring = data.recurring.where((r) => r.active);
        Widget group(String title, List<Widget> rows) => DeskPanel(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  ...rows
                ]));
        final panels = <Widget>[
          group('الميزانيات السارية', [
            if (budgets.isEmpty)
              const Text('لا توجد ميزانية سارية',
                  style: TextStyle(color: DeskColors.muted)),
            for (final b in budgets)
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(b.category),
                  subtitle: Text('تنتهي في ${formatDate(b.endsAt)}'),
                  trailing: Text(formatAmount(b.amount)))
          ]),
          group('العمليات الدورية النشطة', [
            if (recurring.isEmpty)
              const Text('لا توجد عملية دورية نشطة',
                  style: TextStyle(color: DeskColors.muted)),
            for (final r in recurring)
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(r.title),
                  subtitle: Text(formatDate(r.nextDate)),
                  trailing: Text(formatAmount(r.amount),
                      style: TextStyle(
                          color: r.kind == RecurringKind.income
                              ? DeskColors.income
                              : DeskColors.coral)))
          ]),
          group('إنجاز الخطة الشخصية', [
            for (final (kind, label) in const [
              (PlannerKind.goal, 'الأهداف'),
              (PlannerKind.challenge, 'التحديات'),
              (PlannerKind.task, 'المهام')
            ])
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(label),
                  trailing: Text(
                      '${data.planner.where((p) => p.kind == kind && p.completed).length} من ${data.planner.where((p) => p.kind == kind).length} مكتمل')),
          ]),
        ];
        return LayoutBuilder(builder: (context, box) {
          final columns = box.maxWidth >= 990
              ? 3
              : box.maxWidth >= 680
                  ? 2
                  : 1;
          final width = (box.maxWidth - (columns - 1) * 12) / columns;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            for (final panel in panels) SizedBox(width: width, child: panel),
          ]);
        });
      });
}
