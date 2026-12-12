import 'package:flutter/material.dart';

import '../../../core/models/finance_planning_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/desktop_glass.dart';

class DesktopBudgetView extends StatelessWidget {
  const DesktopBudgetView({
    super.key,
    required this.active,
    required this.plans,
    required this.spent,
    required this.onBudget,
    required this.onCommitments,
  });

  final BudgetPlanRecord? active;
  final List<BudgetPlanRecord> plans;
  final double spent;
  final VoidCallback onBudget, onCommitments;

  @override
  Widget build(BuildContext context) {
    final budget = active;
    final limit = budget?.amount ?? 0;
    final remaining = limit - spent;
    final exceeded = remaining < 0;
    final fraction = limit > 0 ? (spent / limit).clamp(0.0, 1.0) : 0.0;
    final summary = budget == null
        ? DesktopEmptyPanel(
            icon: Icons.donut_large_outlined,
            title: 'ابدأ ميزانيتك',
            message:
                'حدد سقف الصرف في المحفظة لأسبوع أو شهر لتتابع الاستهلاك والمتبقي.',
            action: FilledButton.icon(
                onPressed: onBudget,
                icon: const Icon(Icons.add),
                label: const Text('تحديد الميزانية')))
        : DesktopGlass(
            padding: const EdgeInsets.all(20),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('الميزانية الحالية',
                        style: Theme.of(context).textTheme.titleLarge),
                    OutlinedButton.icon(
                        onPressed: onBudget,
                        icon: const Icon(Icons.tune, size: 17),
                        label: const Text('تحديد ميزانية')),
                  ]),
              Text(
                  '${formatDate(budget.startsAt)} – ${formatDate(budget.endsAt)}',
                  style: const TextStyle(color: AppColors.darkMuted)),
              const SizedBox(height: 18),
              Wrap(spacing: 26, runSpacing: 12, children: [
                _BudgetMetric('المخطط', limit, AppColors.primaryLight),
                _BudgetMetric('الفعلي', spent, AppColors.lightBackground),
                _BudgetMetric(exceeded ? 'التجاوز' : 'المتبقي', remaining.abs(),
                    exceeded ? AppColors.dangerLight : AppColors.successLight),
              ]),
              const SizedBox(height: 14),
              LinearProgressIndicator(
                  value: fraction,
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(8),
                  color: exceeded
                      ? AppColors.dangerLight
                      : AppColors.primaryLight),
            ]),
          );
    final side = DesktopGlass(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('الديون والأقساط والسلف',
            style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text('راجع الاستحقاقات والمدفوع والمتبقي.',
            style: TextStyle(color: AppColors.darkMuted)),
        const SizedBox(height: 10),
        OutlinedButton.icon(
            onPressed: onCommitments,
            icon: const Icon(Icons.arrow_forward, size: 17),
            label: const Text('إدارة الالتزامات')),
      ]),
    );
    return ListView(children: [
      LayoutBuilder(
          builder: (context, box) => box.maxWidth >= 800
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: summary),
                  const SizedBox(width: 14),
                  SizedBox(width: 286, child: side),
                ])
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                      summary,
                      const SizedBox(height: 14),
                      side,
                    ])),
      if (plans.isNotEmpty) ...[
        const SizedBox(height: 14),
        DesktopGlass(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('سجل الميزانيات',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                for (final plan in plans)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_today_outlined,
                        color: AppColors.primaryLight),
                    title: Text(plan.period == BudgetPeriod.weekly
                        ? 'أسبوعية'
                        : 'شهرية'),
                    subtitle: Text(formatDate(plan.startsAt)),
                    trailing: Text(formatAmount(plan.amount)),
                  ),
              ],
            )),
      ],
    ]);
  }
}

class _BudgetMetric extends StatelessWidget {
  const _BudgetMetric(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(color: AppColors.darkMuted, fontSize: 12)),
        Text(formatAmount(value),
            style: TextStyle(
                color: color, fontSize: 21, fontWeight: FontWeight.w700)),
      ]);
}
