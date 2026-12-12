import 'package:solar_icons/solar_icons.dart';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/models/domain_models.dart';
import '../../core/models/finance_planning_models.dart';
import '../../core/models/financial_commitment_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';
import '../home/home_shell.dart';
import '../accounts/accounts_page.dart';

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = Get.find<SessionController>();
    final repository = Get.find<AppRepository>();
    return Obx(() {
      final account = session.selectedAccount.value;
      final profile = session.profile.value;
      if (account == null || profile == null) {
        return Scaffold(
            appBar: AppBar(title: const Text('التقارير والإحصاءات')),
            body: EmptyState(
                icon: SolarIconsOutline.graph,
                title: 'اختر حسابًا للتقرير',
                message: 'افتح الحسابات المالية واختر حسابًا لعرض مؤشراته.',
                actionLabel: 'فتح الحسابات',
                onAction: () {
                  if (const bool.fromEnvironment('SARFIYAT_DESKTOP')) {
                    Get.to(() => const AccountsPage());
                    return;
                  }
                  Get.find<HomeNavigationController>().open(1);
                  Navigator.of(context).pop();
                }));
      }
      final canManage = account.ownerUid == profile.uid;
      return StreamBuilder<List<ExpenseListRecord>>(
        stream: repository.watchLists(account.id, profile,
            kind: ListKind.regular, isAccountOwner: canManage),
        builder: (context, listSnapshot) {
          final lists = listSnapshot.data ?? const <ExpenseListRecord>[];
          return StreamBuilder<Map<String, double>>(
            stream: repository.watchVisibleListTotals(
                account: account, lists: lists, profile: profile),
            builder: (context, totalSnapshot) =>
                StreamBuilder<List<MoneyOperation>>(
              stream: repository.watchRecentOperations(account.id,
                  createdByUid: canManage ? null : profile.uid),
              builder: (context, operationSnapshot) =>
                  StreamBuilder<List<TreasuryRecord>>(
                stream: repository.watchTreasuries(account.id,
                    ownerUid: profile.uid),
                builder: (context, treasurySnapshot) =>
                    StreamBuilder<List<DebtRecord>>(
                  stream: repository.watchDebts(),
                  builder: (context, debtSnapshot) =>
                      StreamBuilder<List<InstallmentPlanRecord>>(
                    stream: repository.watchInstallmentPlans(),
                    builder: (context, installmentSnapshot) =>
                        StreamBuilder<List<RecurringTransactionRecord>>(
                      stream: repository.watchRecurringTransactions(),
                      builder: (context, recurringSnapshot) => _ReportsBody(
                        account: account,
                        lists: lists,
                        totals: totalSnapshot.data ?? const {},
                        operations: operationSnapshot.data ?? const [],
                        treasuries: treasurySnapshot.data ?? const [],
                        debts: debtSnapshot.data ?? const [],
                        installments: installmentSnapshot.data ?? const [],
                        recurring: recurringSnapshot.data ?? const [],
                        canManage: canManage,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    });
  }
}

class _ReportsBody extends StatelessWidget {
  const _ReportsBody(
      {required this.account,
      required this.lists,
      required this.totals,
      required this.operations,
      required this.treasuries,
      required this.debts,
      required this.installments,
      required this.recurring,
      required this.canManage});
  final FinancialAccount account;
  final List<ExpenseListRecord> lists;
  final Map<String, double> totals;
  final List<MoneyOperation> operations;
  final List<TreasuryRecord> treasuries;
  final List<DebtRecord> debts;
  final List<InstallmentPlanRecord> installments;
  final List<RecurringTransactionRecord> recurring;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    bool currentMonth(DateTime value) =>
        value.year == now.year && value.month == now.month;
    final monthOps = operations.where((item) => currentMonth(item.date));
    final income = monthOps
        .where((item) => item.type == 'credit')
        .fold<double>(0, (sum, item) => sum + item.amount);
    final expense = monthOps
        .where((item) => item.type != 'credit' && item.type != 'transfer')
        .fold<double>(0, (sum, item) => sum + item.amount);
    final totalExpenses =
        totals.values.fold<double>(0, (sum, item) => sum + item);
    final fund = treasuries.fold<double>(0, (sum, item) => sum + item.balance);
    final openDue = debts
            .where((item) => !item.isCompleted)
            .fold<double>(0, (sum, item) => sum + item.remainingAmount) +
        installments
            .where((item) => !item.isCompleted)
            .fold<double>(0, (sum, item) => sum + item.remainingAmount);
    final biggest = operations.isEmpty
        ? null
        : operations.reduce((a, b) => a.amount > b.amount ? a : b);
    final recurringIncome = recurring
        .where((item) => item.active && item.kind == RecurringKind.income)
        .fold<double>(0, (sum, item) => sum + item.amount);
    final recurringExpense = recurring
        .where((item) => item.active && item.kind == RecurringKind.expense)
        .fold<double>(0, (sum, item) => sum + item.amount);
    final dueNext = debts
            .where((item) => !item.isCompleted)
            .fold<double>(0, (sum, item) => sum + item.installmentAmount) +
        installments
            .where((item) => !item.isCompleted)
            .fold<double>(0, (sum, item) => sum + item.installmentAmount);
    final projectedNet = recurringIncome - recurringExpense - dueNext;
    final exceptions = <_ExceptionData>[
      if (fund < 0)
        _ExceptionData(
            'صندوق سالب',
            'رصيد الصندوق ${formatAmount(fund)} ويحتاج إلى مراجعة.',
            AppColors.danger,
            SolarIconsOutline.wallet),
      if (biggest != null && biggest.amount > math.max(expense * .35, 100000))
        _ExceptionData(
            'مصروف كبير',
            '${biggest.title} بقيمة ${formatAmount(biggest.amount)}.',
            AppColors.accent,
            SolarIconsOutline.graphUp),
      if (openDue > 0)
        _ExceptionData(
            'التزامات مفتوحة',
            'المتبقي في الديون والأقساط ${formatAmount(openDue)}.',
            AppColors.primary,
            SolarIconsOutline.calendar),
      if (lists.isEmpty)
        _ExceptionData('الحساب بلا قوائم', 'لا توجد قوائم نشطة لهذا الحساب.',
            AppColors.primary, SolarIconsOutline.clipboardAdd),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('التقارير والإحصاءات'), actions: [
        IconButton(
            tooltip: 'تحديث',
            onPressed: () => Get.forceAppUpdate(),
            icon: const Icon(SolarIconsOutline.refresh)),
        const SizedBox(width: 8)
      ]),
      body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 126),
          children: [
            _MonthlyHero(
                account: account.name,
                income: income,
                expense: expense,
                net: income - expense,
                openDue: openDue),
            const SizedBox(height: 24),
            const SectionTitle('مقارنة آخر 6 أشهر'),
            const SizedBox(height: 10),
            const Wrap(spacing: 16, runSpacing: 8, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.circle, size: 10, color: AppColors.success),
                SizedBox(width: 6),
                Text('الإيرادات')
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.circle, size: 10, color: AppColors.danger),
                SizedBox(width: 6),
                Text('المصروفات')
              ]),
            ]),
            const SizedBox(height: 12),
            _ComparisonChart(operations: operations),
            const SizedBox(height: 24),
            const SectionTitle('التدفق النقدي المتوقع'),
            const SizedBox(height: 10),
            _ProjectedCashFlow(
                income: recurringIncome,
                recurringExpense: recurringExpense,
                installments: dueNext,
                net: projectedNet),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(
                  child: _StatCard('خلاصة الصرفيات', totalExpenses,
                      SolarIconsOutline.pieChart, AppColors.danger)),
              const SizedBox(width: 10),
              Expanded(
                  child: _StatCard(
                      'رصيد الصندوق',
                      fund,
                      SolarIconsOutline.buildings,
                      fund < 0 ? AppColors.danger : AppColors.primary))
            ]),
            const SizedBox(height: 24),
            const SectionTitle('استثناءات تحتاج مراجعة'),
            const SizedBox(height: 10),
            if (exceptions.isEmpty)
              const SoftCard(
                  child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: IconBadge(SolarIconsOutline.verifiedCheck,
                          color: AppColors.secondary),
                      title: Text('المؤشرات مستقرة'),
                      subtitle:
                          Text('لا توجد استثناءات واضحة في البيانات الحالية.')))
            else
              ...exceptions.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: SoftCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        IconBadge(item.icon, color: item.color, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(item.title,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text(item.message,
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant))
                            ]))
                      ])))),
            const SizedBox(height: 18),
            const SectionTitle('أكبر البنود والقوائم'),
            const SizedBox(height: 10),
            if (lists.isEmpty)
              const SoftCard(
                  child: EmptyState(
                      icon: SolarIconsOutline.chart,
                      title: 'لا توجد بيانات',
                      message: 'أضف مصروفات لتظهر تفاصيل التقرير.'))
            else
              SoftCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                      children: (lists.toList()
                            ..sort((a, b) => (totals[b.id] ?? 0)
                                .compareTo(totals[a.id] ?? 0)))
                          .take(6)
                          .toList()
                          .indexed
                          .map((entry) => Column(children: [
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 11),
                                    child: Row(children: [
                                      Container(
                                          width: 28,
                                          height: 28,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                              color: AppColors.primary
                                                  .withValues(alpha: .1),
                                              borderRadius:
                                                  BorderRadius.circular(9)),
                                          child: Text('${entry.$1 + 1}',
                                              style: const TextStyle(
                                                  color: AppColors.primary,
                                                  fontWeight:
                                                      FontWeight.w800))),
                                      const SizedBox(width: 10),
                                      Expanded(
                                          child: Text(entry.$2.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis)),
                                      Text(
                                          formatAmount(
                                              totals[entry.$2.id] ?? 0),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800))
                                    ])),
                                if (entry.$1 < math.min(lists.length, 6) - 1)
                                  const Divider(height: 1)
                              ]))
                          .toList())),
            if (canManage) ...[
              const SizedBox(height: 24),
              SoftCard(
                  child: Row(children: [
                const IconBadge(SolarIconsOutline.shieldUser,
                    color: AppColors.primary),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      const Text('مؤشر المالك',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(
                          exceptions.isEmpty
                              ? 'كل الحسابات الحالية مستقرة.'
                              : '${exceptions.length} مؤشرات تحتاج إلى مراجعتك.',
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant))
                    ]))
              ])),
            ],
          ]),
    );
  }
}

class _MonthlyHero extends StatelessWidget {
  const _MonthlyHero(
      {required this.account,
      required this.income,
      required this.expense,
      required this.net,
      required this.openDue});
  final String account;
  final double income;
  final double expense;
  final double net;
  final double openDue;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(29),
          boxShadow: [
            BoxShadow(
                color: AppColors.primary.withValues(alpha: .06),
                blurRadius: 14,
                offset: const Offset(0, 4))
          ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('اللوحة الشهرية',
            style: TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 4),
        Text(account,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 20)),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
              child:
                  _HeroNumber('الدخل', income, color: AppColors.successLight)),
          Expanded(
              child: _HeroNumber('المصروف', expense,
                  color: AppColors.dangerLight)),
          Expanded(
              child: _HeroNumber('الصافي', net,
                  color: net < 0
                      ? AppColors.dangerLight
                      : AppColors.successLight)),
          Expanded(child: _HeroNumber('مفتوح', openDue))
        ])
      ]));
}

class _HeroNumber extends StatelessWidget {
  const _HeroNumber(this.label, this.value, {this.color = Colors.white});
  final Color color;
  final String label;
  final double value;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(color: Colors.white70, fontSize: 9.5)),
        const SizedBox(height: 5),
        Text(formatAmount(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w800, fontSize: 11.5))
      ]);
}

class _ComparisonChart extends StatelessWidget {
  const _ComparisonChart({required this.operations});
  final List<MoneyOperation> operations;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months =
        List.generate(6, (i) => DateTime(now.year, now.month - (5 - i), 1));
    final values = months.map((month) {
      final items = operations.where((item) =>
          item.date.year == month.year && item.date.month == month.month);
      return (
        items
            .where((x) => x.type == 'credit')
            .fold<double>(0, (s, x) => s + x.amount),
        items
            .where((x) => x.type != 'credit' && x.type != 'transfer')
            .fold<double>(0, (s, x) => s + x.amount)
      );
    }).toList();
    final maxValue =
        values.fold<double>(1, (m, v) => math.max(m, math.max(v.$1, v.$2)));
    return SoftCard(
        child: SizedBox(
            height: 210,
            child: BarChart(BarChartData(
                maxY: maxValue * 1.2,
                alignment: BarChartAlignment.spaceAround,
                gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxValue / 3,
                    getDrawingHorizontalLine: (_) => FlLine(
                        color: Theme.of(context).dividerColor,
                        strokeWidth: .6)),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              final i = value.toInt();
                              if (i < 0 || i >= months.length) {
                                return const SizedBox();
                              }
                              return Padding(
                                  padding: const EdgeInsets.only(top: 7),
                                  child: Text('${months[i].month}',
                                      style: const TextStyle(fontSize: 10)));
                            }))),
                barGroups: List.generate(
                    6,
                    (i) => BarChartGroupData(x: i, barRods: [
                          BarChartRodData(
                              toY: values[i].$1,
                              color: AppColors.secondary,
                              width: 8,
                              borderRadius: BorderRadius.circular(5)),
                          BarChartRodData(
                              toY: values[i].$2,
                              color: AppColors.danger,
                              width: 8,
                              borderRadius: BorderRadius.circular(5))
                        ]))))));
  }
}

class _ProjectedCashFlow extends StatelessWidget {
  const _ProjectedCashFlow(
      {required this.income,
      required this.recurringExpense,
      required this.installments,
      required this.net});
  final double income;
  final double recurringExpense;
  final double installments;
  final double net;
  @override
  Widget build(BuildContext context) => SoftCard(
          child: Column(children: [
        Row(children: [
          const IconBadge(SolarIconsOutline.graphUp,
              color: AppColors.secondary),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('الدورة القادمة',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 3),
                Text(
                    net < 0
                        ? 'يوجد عجز متوقع يحتاج تخطيطًا'
                        : 'التدفق المتوقع موجب',
                    style: TextStyle(
                        fontSize: 11,
                        color:
                            net < 0 ? AppColors.danger : AppColors.secondary))
              ])),
          Text(formatAmount(net),
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: net < 0 ? AppColors.danger : AppColors.secondary))
        ]),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: _FlowPart('دخل دوري', income, AppColors.secondary)),
          Expanded(
              child: _FlowPart('صرف دوري', recurringExpense, AppColors.danger)),
          Expanded(child: _FlowPart('أقساط', installments, AppColors.primary))
        ])
      ]));
}

class _FlowPart extends StatelessWidget {
  const _FlowPart(this.label, this.value, this.color);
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
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AppColors.foreground(context, color)))
      ]);
}

class _StatCard extends StatelessWidget {
  const _StatCard(this.title, this.value, this.icon, this.color);
  final String title;
  final double value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => SoftCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconBadge(icon, color: color, size: 43),
        const SizedBox(height: 12),
        Text(title,
            style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text(formatAmount(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.foreground(context, color)))
      ]));
}

class _ExceptionData {
  const _ExceptionData(this.title, this.message, this.color, this.icon);
  final String title;
  final String message;
  final Color color;
  final IconData icon;
}
