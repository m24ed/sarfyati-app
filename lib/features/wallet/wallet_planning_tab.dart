import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/models/domain_models.dart';
import '../../core/models/finance_planning_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/ui_kit.dart';
import '../../core/widgets/desktop_detail_workspace.dart';
import '../../core/widgets/desktop_glass.dart';
import '../../data/app_repository.dart';
import '../commitments/commitments_page.dart';
import 'presentation/desktop_budget_view.dart';

enum PlanningSection { all, budget, recurring }

class FinancialPlanningPage extends StatelessWidget {
  const FinancialPlanningPage({super.key, required this.section});
  final PlanningSection section;
  @override
  Widget build(BuildContext context) => isDesktopDashboard
      ? DesktopFeaturePage(
          title: section == PlanningSection.budget
              ? 'الميزانية'
              : 'العمليات الدورية',
          section: 'التخطيط والتقارير',
          body: WalletPlanningTab(section: section),
        )
      : Scaffold(
          appBar: AppBar(
              title: Text(section == PlanningSection.budget
                  ? 'الميزانية'
                  : 'العمليات الدورية')),
          body: WalletPlanningTab(section: section),
        );
}

class WalletPlanningTab extends StatelessWidget {
  const WalletPlanningTab({super.key, this.section = PlanningSection.all});
  final PlanningSection section;

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<AppRepository>();
    return StreamBuilder<List<BudgetPlanRecord>>(
      stream: repository.watchBudgetPlans(),
      builder: (context, budgetSnapshot) =>
          StreamBuilder<List<WalletTransactionRecord>>(
        stream: repository.watchWalletTransactions(),
        builder: (context, transactionSnapshot) =>
            StreamBuilder<List<RecurringTransactionRecord>>(
          stream: repository.watchRecurringTransactions(),
          builder: (context, recurringSnapshot) {
            final budgets = budgetSnapshot.data ?? const <BudgetPlanRecord>[];
            final transactions =
                transactionSnapshot.data ?? const <WalletTransactionRecord>[];
            final recurring =
                recurringSnapshot.data ?? const <RecurringTransactionRecord>[];
            final now = DateTime.now();
            final active = budgets.firstWhereOrNull((item) =>
                !now.isBefore(item.startsAt) && now.isBefore(item.endsAt));
            final spent = active == null
                ? 0.0
                : transactions
                    .where((item) =>
                        item.isExpense &&
                        !item.date.isBefore(active.startsAt) &&
                        item.date.isBefore(active.endsAt))
                    .fold<double>(0, (sum, item) => sum + item.amount);
            if (isDesktopDashboard && section == PlanningSection.budget) {
              if (budgetSnapshot.hasError || transactionSnapshot.hasError) {
                return const Align(
                    alignment: Alignment.topCenter,
                    child: DesktopEmptyPanel(
                      icon: Icons.cloud_off_outlined,
                      title: 'تعذر تحميل الميزانية',
                      message: 'تحقق من الاتصال ثم أعد فتح الصفحة.',
                    ));
              }
              if (!budgetSnapshot.hasData || !transactionSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return DesktopBudgetView(
                active: active,
                plans: budgets,
                spent: spent,
                onBudget: () => _showBudgetForm(context, repository),
                onCommitments: () => Get.to(() => const CommitmentsPage()),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 128),
              children: [
                if (section != PlanningSection.recurring)
                  _BudgetHero(
                      budget: active,
                      spent: spent,
                      onAdd: () => _showBudgetForm(context, repository)),
                const SizedBox(height: 18),
                SoftCard(
                  onTap: () => Get.to(() => const CommitmentsPage()),
                  child: Row(children: [
                    const IconBadge(SolarIconsOutline.handShake,
                        color: AppColors.primary, size: 54),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('الديون والأقساط والسلف',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text('تابع الاستحقاقات والمدفوع والمتبقي',
                              style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontSize: 12)),
                        ])),
                    const Icon(SolarIconsOutline.altArrowLeft),
                  ]),
                ),
                const SizedBox(height: 24),
                if (section != PlanningSection.budget) ...[
                  SectionTitle('المصروفات والإيرادات الدورية',
                      action: 'إضافة',
                      onAction: () => _showRecurringForm(context, repository)),
                  const SizedBox(height: 10),
                  if (recurring.isEmpty)
                    SoftCard(
                        child: EmptyState(
                            icon: SolarIconsOutline.calendarMark,
                            title: 'لا توجد عمليات دورية',
                            message:
                                'أضف الراتب أو الإيجار أو الوقود أو الاشتراكات لتوقع التدفق النقدي.'))
                  else
                    ...recurring.map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SoftCard(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 15, vertical: 12),
                            child: Row(children: [
                              IconBadge(
                                  item.kind == RecurringKind.income
                                      ? SolarIconsOutline.arrowLeftDown
                                      : SolarIconsOutline.arrowRightUp,
                                  color: item.kind == RecurringKind.income
                                      ? AppColors.secondary
                                      : AppColors.danger,
                                  size: 45),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(item.title,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 3),
                                    Text(
                                        '${item.category} • ${_frequencyLabel(item.frequency)} • ${formatDate(item.nextDate)}',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant)),
                                  ])),
                              Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(formatAmount(item.amount),
                                        style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: item.kind ==
                                                    RecurringKind.income
                                                ? AppColors.secondary
                                                : AppColors.danger)),
                                    SizedBox(
                                        height: 30,
                                        child: Switch(
                                            value: item.active,
                                            onChanged: (value) =>
                                                repository.setRecurringActive(
                                                    item.id, value))),
                                  ]),
                            ]),
                          ),
                        )),
                  if (recurring.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _CashFlowPreview(items: recurring),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BudgetHero extends StatelessWidget {
  const _BudgetHero(
      {required this.budget, required this.spent, required this.onAdd});
  final BudgetPlanRecord? budget;
  final double spent;
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) {
    final limit = budget?.amount ?? 0;
    final progress = limit <= 0 ? 0.0 : (spent / limit).clamp(0.0, 1.0);
    final exceeded = limit > 0 && spent > limit;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withValues(alpha: .06),
              blurRadius: 14,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(14)),
              child: const Icon(SolarIconsOutline.target, color: Colors.white)),
          const SizedBox(width: 12),
          const Expanded(
              child: Text('ميزانيتي',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800))),
          TextButton(
              onPressed: onAdd,
              style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: .12)),
              child: Text(budget == null ? 'تحديد' : 'تعديل')),
        ]),
        const SizedBox(height: 18),
        if (budget == null)
          const Text('حدد ميزانية أسبوعية أو شهرية لتعرف أين تقف من خطتك.',
              style: TextStyle(color: Colors.white70, height: 1.5))
        else ...[
          Row(children: [
            Expanded(
                child:
                    _BudgetValue(label: 'المخطط', value: formatAmount(limit))),
            Expanded(
                child:
                    _BudgetValue(label: 'الفعلي', value: formatAmount(spent))),
            Expanded(
                child: _BudgetValue(
                    label: exceeded ? 'تجاوز' : 'متبقي',
                    value: formatAmount((limit - spent).abs()))),
          ]),
          const SizedBox(height: 16),
          ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 9,
                  backgroundColor: Colors.white24,
                  valueColor: AlwaysStoppedAnimation(exceeded
                      ? AppColors.dangerLight
                      : AppColors.successLight))),
          const SizedBox(height: 8),
          Text(
              '${budget!.period == BudgetPeriod.weekly ? 'أسبوعية' : 'شهرية'} • ${(spent / limit * 100).clamp(0, 999).toStringAsFixed(0)}% مستخدم',
              style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ]),
    );
  }
}

class _BudgetValue extends StatelessWidget {
  const _BudgetValue({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 10)),
        const SizedBox(height: 4),
        Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13))
      ]);
}

class _CashFlowPreview extends StatelessWidget {
  const _CashFlowPreview({required this.items});
  final List<RecurringTransactionRecord> items;
  @override
  Widget build(BuildContext context) {
    final active = items.where((item) => item.active);
    final income = active
        .where((item) => item.kind == RecurringKind.income)
        .fold<double>(0, (sum, item) => sum + item.amount);
    final expense = active
        .where((item) => item.kind == RecurringKind.expense)
        .fold<double>(0, (sum, item) => sum + item.amount);
    final net = income - expense;
    return SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const IconBadge(SolarIconsOutline.graphUp, color: AppColors.secondary),
        const SizedBox(width: 12),
        Text('التدفق المتوقع للدورة القادمة',
            style: Theme.of(context).textTheme.titleMedium)
      ]),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: _FlowMetric('إيرادات', income, AppColors.secondary)),
        Expanded(child: _FlowMetric('مصروفات', expense, AppColors.danger)),
        Expanded(
            child: _FlowMetric(
                'الصافي', net, net < 0 ? AppColors.danger : AppColors.primary))
      ]),
    ]));
  }
}

class _FlowMetric extends StatelessWidget {
  const _FlowMetric(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(label,
            style: TextStyle(
                fontSize: 10,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 5),
        Text(formatAmount(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontWeight: FontWeight.w800, color: color, fontSize: 12))
      ]);
}

Future<void> _showBudgetForm(
    BuildContext context, AppRepository repository) async {
  final amount = TextEditingController();
  var period = BudgetPeriod.monthly;
  final accepted = await showAppBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => StatefulBuilder(
          builder: (context, setState) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('تحديد الميزانية',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 18),
                      SegmentedButton<BudgetPeriod>(
                          segments: const [
                            ButtonSegment(
                                value: BudgetPeriod.weekly,
                                label: Text('أسبوعية')),
                            ButtonSegment(
                                value: BudgetPeriod.monthly,
                                label: Text('شهرية'))
                          ],
                          selected: {
                            period
                          },
                          onSelectionChanged: (value) =>
                              setState(() => period = value.first)),
                      const SizedBox(height: 14),
                      TextField(
                          controller: amount,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                              labelText: 'قيمة الميزانية',
                              prefixIcon: Icon(SolarIconsOutline.banknote))),
                      const SizedBox(height: 18),
                      SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                              onPressed: () =>
                                  Navigator.pop(sheetContext, true),
                              child: const Text('حفظ الميزانية'))),
                    ]),
              )));
  if (accepted != true) return;
  try {
    await repository.saveBudgetPlan(
        amount: double.tryParse(amount.text.replaceAll(',', '')) ?? 0,
        period: period,
        startsAt: DateTime.now());
    showSuccess('تم حفظ الميزانية ومزامنتها');
  } catch (error) {
    showFailure(error);
  }
}

Future<void> _showRecurringForm(
    BuildContext context, AppRepository repository) async {
  final title = TextEditingController();
  final amount = TextEditingController();
  var kind = RecurringKind.expense;
  var frequency = RecurringFrequency.monthly;
  var category = 'إيجار';
  final accepted = await showAppBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => StatefulBuilder(
          builder: (context, setState) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('عملية دورية جديدة',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 16),
                      SegmentedButton<RecurringKind>(
                          segments: const [
                            ButtonSegment(
                                value: RecurringKind.expense,
                                label: Text('مصروف')),
                            ButtonSegment(
                                value: RecurringKind.income,
                                label: Text('إيراد'))
                          ],
                          selected: {
                            kind
                          },
                          onSelectionChanged: (value) =>
                              setState(() => kind = value.first)),
                      const SizedBox(height: 14),
                      TextField(
                          controller: title,
                          decoration: const InputDecoration(
                              labelText: 'اسم العملية',
                              hintText: 'مثال: إيجار المنزل')),
                      const SizedBox(height: 12),
                      TextField(
                          controller: amount,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: 'المبلغ')),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                          icon: const Icon(SolarIconsOutline.altArrowDown),
                          initialValue: category,
                          decoration:
                              const InputDecoration(labelText: 'التصنيف'),
                          items: [
                            'إيجار',
                            'راتب',
                            'وقود',
                            'اشتراكات',
                            'صيانة',
                            'أخرى'
                          ]
                              .map((value) => DropdownMenuItem(
                                  value: value, child: Text(value)))
                              .toList(),
                          onChanged: (value) =>
                              setState(() => category = value!)),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<RecurringFrequency>(
                          icon: const Icon(SolarIconsOutline.altArrowDown),
                          initialValue: frequency,
                          decoration:
                              const InputDecoration(labelText: 'التكرار'),
                          items: RecurringFrequency.values
                              .map((value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(_frequencyLabel(value))))
                              .toList(),
                          onChanged: (value) =>
                              setState(() => frequency = value!)),
                      const SizedBox(height: 18),
                      SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                              onPressed: () =>
                                  Navigator.pop(sheetContext, true),
                              child: const Text('حفظ العملية'))),
                    ]),
              )));
  if (accepted != true) return;
  try {
    await repository.saveRecurringTransaction(
        title: title.text,
        amount: double.tryParse(amount.text.replaceAll(',', '')) ?? 0,
        kind: kind,
        frequency: frequency,
        nextDate: DateTime.now(),
        category: category);
    showSuccess('تم حفظ العملية الدورية ومزامنتها');
  } catch (error) {
    showFailure(error);
  }
}

String _frequencyLabel(RecurringFrequency value) => switch (value) {
      RecurringFrequency.weekly => 'كل أسبوع',
      RecurringFrequency.monthly => 'كل شهر',
      RecurringFrequency.everyTwoMonths => 'كل شهرين',
      RecurringFrequency.yearly => 'كل سنة'
    };
