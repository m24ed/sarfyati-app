import '../notifications/notifications_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/models/domain_models.dart';
import '../../core/finance/shared_fund.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';
import '../home/home_shell.dart';
import '../home/quick_access_drawer.dart';
import 'home_finance_tools.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = Get.find<SessionController>();
    final repository = Get.find<AppRepository>();
    return Obx(() {
      final profile = session.profile.value;
      final selectedId = session.activeAccountId;
      if (profile == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return StreamBuilder<List<FinancialAccount>>(
        stream: repository.watchAccounts(profile),
        builder: (context, accountSnapshot) {
          final accounts = accountSnapshot.data ?? const <FinancialAccount>[];
          final account =
              accounts.firstWhereOrNull((item) => item.id == selectedId) ??
                  accounts.firstOrNull;
          if (account != null &&
              session.selectedAccount.value?.id != account.id) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted &&
                  session.profile.value?.uid == profile.uid &&
                  session.activeAccountId == selectedId) {
                session.chooseAccount(account);
              }
            });
          }
          return StreamBuilder<double>(
            stream: repository.watchWalletBalance(),
            builder: (context, walletSnapshot) =>
                StreamBuilder<List<WalletTransactionRecord>>(
              stream: repository.watchWalletTransactions(),
              builder: (context, walletTxSnapshot) => _AccountDashboardData(
                key: ValueKey(account?.id),
                account: account,
                profile: profile,
                repository: repository,
                walletBalance: walletSnapshot.data ?? 0,
                walletTransactions:
                    walletTxSnapshot.data ?? const <WalletTransactionRecord>[],
              ),
            ),
          );
        },
      );
    });
  }
}

class _AccountDashboardData extends StatelessWidget {
  const _AccountDashboardData(
      {super.key,
      required this.account,
      required this.profile,
      required this.repository,
      required this.walletBalance,
      required this.walletTransactions});
  final FinancialAccount? account;
  final AppUserProfile profile;
  final AppRepository repository;
  final double walletBalance;
  final List<WalletTransactionRecord> walletTransactions;

  @override
  Widget build(BuildContext context) {
    final current = account;
    if (current == null) {
      return DashboardContent(
          profile: profile,
          account: null,
          walletBalance: walletBalance,
          fundBalance: 0,
          expensesTotal: 0,
          lists: const [],
          operations: const [],
          walletTransactions: walletTransactions);
    }
    final canManage = current.ownerUid == profile.uid;
    return StreamBuilder<SharedFund?>(
      key: ValueKey((current.id, current.summaryClosed)),
      stream: Get.find<SessionController>().fundFor(current),
      builder: (context, treasurySnapshot) =>
          StreamBuilder<List<ExpenseListRecord>>(
        stream: repository.watchLists(current.id, profile,
            kind: ListKind.regular, isAccountOwner: canManage),
        builder: (context, listsSnapshot) {
          final lists = listsSnapshot.data ?? const <ExpenseListRecord>[];
          return StreamBuilder<Map<String, double>>(
            stream: repository.watchVisibleListTotals(
                account: current, lists: lists, profile: profile),
            builder: (context, totalsSnapshot) =>
                StreamBuilder<List<MoneyOperation>>(
              stream: repository.watchRecentOperations(current.id,
                  createdByUid: canManage ? null : profile.uid),
              builder: (context, operationSnapshot) {
                final fund = treasurySnapshot.data?.balance ??
                    treasurySnapshot.data?.total ??
                    0;
                final expenses =
                    (totalsSnapshot.data ?? const <String, double>{})
                        .values
                        .fold<double>(0, (sum, value) => sum + value);
                return DashboardContent(
                    profile: profile,
                    account: current,
                    walletBalance: walletBalance,
                    fundBalance: fund,
                    expensesTotal: expenses,
                    visibleListTotals: totalsSnapshot.data ?? const {},
                    lists: lists,
                    operations:
                        operationSnapshot.data ?? const <MoneyOperation>[],
                    walletTransactions: walletTransactions);
              },
            ),
          );
        },
      ),
    );
  }
}

class DashboardContent extends StatelessWidget {
  const DashboardContent(
      {super.key,
      required this.profile,
      required this.account,
      required this.walletBalance,
      required this.fundBalance,
      required this.expensesTotal,
      this.visibleListTotals = const {},
      required this.lists,
      required this.operations,
      required this.walletTransactions});
  final AppUserProfile profile;
  final FinancialAccount? account;
  final double walletBalance;
  final double fundBalance;
  final double expensesTotal;
  final Map<String, double> visibleListTotals;
  final List<ExpenseListRecord> lists;
  final List<MoneyOperation> operations;
  final List<WalletTransactionRecord> walletTransactions;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final todaysOps = operations
        .where((item) =>
            item.date.year == today.year &&
            item.date.month == today.month &&
            item.date.day == today.day)
        .toList();
    final todaysWallet = walletTransactions
        .where((item) =>
            item.date.year == today.year &&
            item.date.month == today.month &&
            item.date.day == today.day)
        .toList();
    final todayOut = todaysOps
            .where((item) => item.type == 'debit' || item.type == 'expense')
            .fold<double>(0, (sum, item) => sum + item.amount) +
        todaysWallet
            .where((item) => item.isExpense)
            .fold<double>(0, (sum, item) => sum + item.amount);
    final todayIn = todaysOps
            .where((item) => item.type == 'credit')
            .fold<double>(0, (sum, item) => sum + item.amount) +
        todaysWallet
            .where((item) => item.isCredit)
            .fold<double>(0, (sum, item) => sum + item.amount);
    final recent = <_ActivityItem>[
      ...operations.map((item) => _ActivityItem(
          title: item.title,
          source: item.source,
          amount: item.amount,
          date: item.date,
          credit: item.type == 'credit')),
      ...walletTransactions.map((item) => _ActivityItem(
          title: item.title,
          source: 'المحفظة • ${item.source}',
          amount: item.amount,
          date: item.date,
          credit: item.isCredit)),
    ]..sort((a, b) => b.date.compareTo(a.date));
    return Scaffold(
      body: PageFrame(
        safeTop: false,
        padding: const EdgeInsets.only(bottom: 112),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _OverviewHero(
            profile: profile,
            fund: fundBalance,
            wallet: walletBalance,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                _BalanceBreakdown(
                  fund: fundBalance,
                  wallet: walletBalance,
                  expenses: expensesTotal,
                  account: account,
                ),
                const SizedBox(height: 22),
                SectionTitle('آخر النشاطات',
                    action: 'عرض التقارير',
                    onAction: () =>
                        Get.find<HomeNavigationController>().openReports()),
                const SizedBox(height: 11),
                if (recent.isEmpty)
                  const SoftCard(
                      child: EmptyState(
                          icon: SolarIconsOutline.history,
                          title: 'لا توجد عمليات بعد',
                          message:
                              'ستظهر هنا إضافات الصندوق والمحفظة والمصروفات.'))
                else
                  SoftCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      child: Column(
                          children: recent
                              .take(6)
                              .toList()
                              .indexed
                              .map((entry) => Column(children: [
                                    _ActivityRow(item: entry.$2),
                                    if (entry.$1 < recent.take(6).length - 1)
                                      const Divider(height: 1),
                                  ]))
                              .toList())),
                const SizedBox(height: 24),
                _TodayStrip(
                    income: todayIn,
                    expense: todayOut,
                    operations: todaysOps.length + todaysWallet.length),
                const SizedBox(height: 26),
                const SectionTitle('اقتراحات ذكية'),
                const SizedBox(height: 11),
                _SmartInsights(
                    operations: operations,
                    todayIncome: todayIn,
                    todayExpense: todayOut,
                    fundBalance: fundBalance,
                    hasAccount: account != null),
                const SizedBox(height: 26),
                if (lists.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  const SectionTitle('القوائم النشطة'),
                  const SizedBox(height: 10),
                  SizedBox(
                      height: 88,
                      child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: lists.take(6).length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final item = lists[index];
                            return Container(
                                width: 160,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                    color:
                                        Theme.of(context).colorScheme.surface,
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                        color: Theme.of(context).dividerColor)),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(item.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800)),
                                      const Spacer(),
                                      Text(
                                          formatAmount(
                                              visibleListTotals[item.id] ??
                                                  (account?.ownerUid ==
                                                          profile.uid
                                                      ? item.total
                                                      : 0)),
                                          style: const TextStyle(
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.w800))
                                    ]));
                          })),
                ],
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile});
  final AppUserProfile profile;

  @override
  Widget build(BuildContext context) => Row(children: [
        IconButton(
          key: const ValueKey('tour-avatar'),
          tooltip: 'فتح الوصول السريع',
          onPressed: () => QuickAccessDrawer.open(context),
          icon: UserAvatar(
              name: profile.name,
              photoUrl: profile.photoUrl,
              radius: 18,
              borderColor: Colors.white70),
        ),
        const SizedBox(width: 10),
        Expanded(
            child: Text(profile.name.split(' ').first,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600))),
        const NotificationsBell(),
      ]);
}

class _OverviewHero extends StatefulWidget {
  const _OverviewHero(
      {required this.profile, required this.fund, required this.wallet});
  final AppUserProfile profile;
  final double fund;
  final double wallet;
  @override
  State<_OverviewHero> createState() => _OverviewHeroState();
}

class _OverviewHeroState extends State<_OverviewHero> {
  final _actionsScroll = ScrollController();
  @override
  void dispose() {
    _actionsScroll.dispose();
    super.dispose();
  }

  bool _fundVisible = true;
  bool _walletVisible = true;

  Widget balance(
      {required String label,
      required double amount,
      required bool visible,
      required VoidCallback onToggle,
      required IconData icon,
      required String id,
      bool prominent = false}) {
    return Row(children: [
      Icon(icon, size: 18, color: AppColors.primaryLight),
      const SizedBox(width: 8),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(width: 12),
      Expanded(
          child: Semantics(
        label: visible ? '$label ${formatAmount(amount)}' : '$label مخفي',
        excludeSemantics: true,
        child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(visible ? formatAmount(amount) : '••••••',
                    key: ValueKey('hero-$id-amount'),
                    maxLines: 1,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: prominent ? 28 : 26,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()])))),
      )),
      IconButton(
          tooltip: '${visible ? 'إخفاء' : 'إظهار'} مبلغ $label',
          onPressed: onToggle,
          icon: Icon(
              visible ? SolarIconsOutline.eye : SolarIconsOutline.eyeClosed,
              size: 20,
              color: Colors.white70)),
    ]);
  }

  @override
  Widget build(BuildContext context) => PhysicalShape(
        key: const ValueKey('dashboard-hero'),
        clipper: const _OvalHeroClipper(),
        color: AppColors.navy,
        shadowColor: AppColors.brandBlue.withValues(alpha: .32),
        elevation: 6,
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned.fill(
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                Color(0xFF344EA5),
                AppColors.primaryDeep,
                Color(0xFF101735)
              ],
                          stops: [
                0,
                .46,
                1
              ])))),
          Positioned.fill(
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: RadialGradient(
                          center: const Alignment(.85, -.95),
                          radius: .95,
                          colors: [
                AppColors.primaryLight.withValues(alpha: .58),
                AppColors.brandBlue.withValues(alpha: .15),
                Colors.transparent
              ],
                          stops: const [
                0,
                .45,
                1
              ])))),
          Positioned.fill(
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: RadialGradient(
                          center: const Alignment(-.1, 1.25),
                          radius: .95,
                          colors: [
                AppColors.brandBlue.withValues(alpha: .85),
                AppColors.primary.withValues(alpha: .32),
                Colors.transparent
              ],
                          stops: const [
                0,
                .5,
                1
              ])))),
          Padding(
              padding: EdgeInsets.fromLTRB(
                  22,
                  MediaQuery.paddingOf(context).top + 12,
                  22,
                  _OvalHeroClipper.depth(MediaQuery.sizeOf(context)
                              .width
                              .clamp(0, AppMetrics.contentWidth)) *
                          .5 +
                      10),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Header(profile: widget.profile),
                    const SizedBox(height: 8),
                    Container(
                        key: const ValueKey('hero-combined-balances'),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                                colors: [
                                  Colors.white.withValues(alpha: .13),
                                  Colors.white.withValues(alpha: .035)
                                ]),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: .16))),
                        child: Column(children: [
                          balance(
                              label: 'الصندوق',
                              amount: widget.fund,
                              visible: _fundVisible,
                              onToggle: () =>
                                  setState(() => _fundVisible = !_fundVisible),
                              icon: SolarIconsOutline.safe2,
                              id: 'fund',
                              prominent: true),
                          Divider(
                              height: 9,
                              color: Colors.white.withValues(alpha: .12)),
                          balance(
                              label: 'المحفظة',
                              amount: widget.wallet,
                              visible: _walletVisible,
                              onToggle: () => setState(
                                  () => _walletVisible = !_walletVisible),
                              icon: SolarIconsOutline.wallet,
                              id: 'wallet'),
                        ])),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                        builder: (context, constraints) =>
                            SingleChildScrollView(
                                key: const ValueKey('dashboard-actions'),
                                controller: _actionsScroll,
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (final action
                                          in <(IconData, String, VoidCallback)>[
                                        (
                                          SolarIconsOutline.pieChart,
                                          'الميزانية',
                                          () => Get.find<
                                                  HomeNavigationController>()
                                              .openFinanceTool(
                                                  HomeFinanceTool.budget)
                                        ),
                                        (
                                          SolarIconsOutline.handShake,
                                          'السلف والديون',
                                          () => Get.find<
                                                  HomeNavigationController>()
                                              .openCommitments()
                                        ),
                                        (
                                          SolarIconsOutline.chart,
                                          'التقارير',
                                          () => Get.find<
                                                  HomeNavigationController>()
                                              .openReports()
                                        ),
                                        (
                                          SolarIconsOutline.usersGroupRounded,
                                          'العملاء',
                                          () => Get.find<
                                                  HomeNavigationController>()
                                              .openClients()
                                        ),
                                        (
                                          Icons.track_changes_rounded,
                                          'الأهداف والتوفير',
                                          () => Get.find<
                                                  HomeNavigationController>()
                                              .openFinanceTool(
                                                  HomeFinanceTool.goals)
                                        ),
                                        (
                                          Icons.groups_rounded,
                                          'حصالة مشتركة',
                                          () => Get.find<
                                                  HomeNavigationController>()
                                              .openFinanceTool(
                                                  HomeFinanceTool.savings)
                                        ),
                                        (
                                          Icons.emoji_events_outlined,
                                          'التحديات',
                                          () => Get.find<
                                                  HomeNavigationController>()
                                              .openFinanceTool(
                                                  HomeFinanceTool.challenges)
                                        ),
                                        (
                                          Icons.checklist_rounded,
                                          'الملاحظات والمهام',
                                          () => Get.find<
                                                  HomeNavigationController>()
                                              .openFinanceTool(
                                                  HomeFinanceTool.notes)
                                        ),
                                      ])
                                        SizedBox(
                                            width: (constraints.maxWidth / 4.35)
                                                .clamp(88.0, 118.0),
                                            child: _HeroAction(
                                                icon: action.$1,
                                                label: action.$2,
                                                onTap: action.$3)),
                                    ]))),
                    const SizedBox(height: 12),
                    Center(
                        child: Semantics(
                      label: 'اسحب الاختصارات لعرض المزيد من الأدوات',
                      child: AnimatedBuilder(
                        animation: _actionsScroll,
                        builder: (context, _) {
                          final extent = _actionsScroll.hasClients
                              ? _actionsScroll.position.maxScrollExtent
                              : 0.0;
                          final progress = extent > 0
                              ? (_actionsScroll.offset / extent).clamp(0.0, 1.0)
                              : 0.0;
                          return Container(
                            key: const ValueKey('dashboard-actions-indicator'),
                            width: 64,
                            height: 4,
                            decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .18),
                                borderRadius: BorderRadius.circular(8)),
                            child: Align(
                              alignment:
                                  AlignmentDirectional(-1 + 2 * progress, 0),
                              child: Container(
                                  width: 24,
                                  height: 4,
                                  decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: .85),
                                      borderRadius: BorderRadius.circular(8))),
                            ),
                          );
                        },
                      ),
                    )),
                  ])),
        ]),
      );
}

class _OvalHeroClipper extends CustomClipper<Path> {
  const _OvalHeroClipper();

  static double depth(double width) => (width * .12).clamp(40, 64);

  @override
  Path getClip(Size size) {
    final radiusX = size.width / 2;
    final radiusY = depth(size.width);
    final shoulderY = size.height - radiusY;
    const kappa = .5522847498;
    return Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, shoulderY)
      ..cubicTo(size.width, shoulderY + radiusY * kappa,
          radiusX + radiusX * kappa, size.height, radiusX, size.height)
      ..cubicTo(radiusX - radiusX * kappa, size.height, 0,
          shoulderY + radiusY * kappa, 0, shoulderY)
      ..close();
  }

  @override
  bool shouldReclip(_OvalHeroClipper oldClipper) => false;
}

class _HeroAction extends StatelessWidget {
  const _HeroAction(
      {required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
          color: Colors.transparent,
          child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: .09),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: .22))),
                        child: Icon(icon, size: 24, color: Colors.white)),
                    const SizedBox(height: 7),
                    Text(label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w500)),
                  ])))));
}

class _BalanceBreakdown extends StatelessWidget {
  const _BalanceBreakdown({
    required this.fund,
    required this.wallet,
    required this.expenses,
    required this.account,
  });
  final double fund;
  final double wallet;
  final double expenses;
  final FinancialAccount? account;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
        key: const ValueKey('dashboard-balances'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        decoration: BoxDecoration(
            color: dark ? AppColors.darkSurface : AppColors.primaryTint,
            borderRadius: BorderRadius.circular(22),
            border:
                Border.all(color: dark ? Colors.white12 : AppColors.border)),
        child: Column(children: [
          if (account != null) ...[
            Text(account!.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color:
                        dark ? AppColors.primaryLight : AppColors.primaryDark,
                    fontSize: 11,
                    fontWeight: FontWeight.w500)),
            const SizedBox(height: 10),
          ],
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                child: _BalanceMetric(
                    label: 'الصرفيات',
                    value: expenses,
                    onTap: () =>
                        Get.find<HomeNavigationController>().openReports())),
          ]),
        ]));
  }
}

class _BalanceMetric extends StatelessWidget {
  const _BalanceMetric({
    required this.label,
    required this.value,
    required this.onTap,
  });
  final String label;
  final double value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
        color: Colors.transparent,
        child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Column(children: [
                  Text(label,
                      style: TextStyle(
                          color: dark
                              ? AppColors.primaryLight
                              : AppColors.primaryDark,
                          fontSize: 11)),
                  const SizedBox(height: 4),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(formatAmount(value),
                          style: TextStyle(
                              color:
                                  dark ? Colors.white : AppColors.primaryDeep,
                              fontSize: 14,
                              fontWeight: FontWeight.w600))),
                ]))));
  }
}

class _TodayStrip extends StatelessWidget {
  const _TodayStrip(
      {required this.income, required this.expense, required this.operations});
  final double income;
  final double expense;
  final int operations;
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: _MiniMetric('دخل اليوم', formatAmount(income),
                SolarIconsOutline.arrowDown, AppColors.secondary)),
        const SizedBox(width: 9),
        Expanded(
            child: _MiniMetric('صرف اليوم', formatAmount(expense),
                SolarIconsOutline.arrowUp, AppColors.danger)),
        const SizedBox(width: 9),
        Expanded(
            child: _MiniMetric('العمليات', '$operations',
                SolarIconsOutline.bolt, AppColors.primary))
      ]);
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric(this.label, this.value, this.icon, this.color);
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => SoftCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 9),
        Text(label,
            style: TextStyle(
                fontSize: 10,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 3),
        Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800))
      ]));
}

class _SmartInsights extends StatelessWidget {
  const _SmartInsights(
      {required this.operations,
      required this.todayIncome,
      required this.todayExpense,
      required this.fundBalance,
      required this.hasAccount});
  final List<MoneyOperation> operations;
  final double todayIncome;
  final double todayExpense;
  final double fundBalance;
  final bool hasAccount;
  @override
  Widget build(BuildContext context) {
    final biggest = operations.isEmpty
        ? null
        : operations.reduce((a, b) => a.amount > b.amount ? a : b);
    final uncategorized = operations.firstWhereOrNull(
        (item) => item.category.isEmpty && item.title.trim().isNotEmpty);
    final insights = <_InsightData>[
      _InsightData(
          SolarIconsOutline.documentText,
          'ملخص اليوم',
          todayIncome == 0 && todayExpense == 0
              ? 'لا توجد حركة مالية مسجلة اليوم.'
              : 'دخل ${formatAmount(todayIncome)} وصرف ${formatAmount(todayExpense)}.',
          AppColors.primary),
      if (fundBalance < 0)
        _InsightData(
            SolarIconsOutline.dangerTriangle,
            'الصندوق يحتاج مراجعة',
            'الرصيد سالب بقيمة ${formatAmount(fundBalance.abs())}.',
            AppColors.danger)
      else if (biggest != null)
        _InsightData(
            SolarIconsOutline.graphUp,
            'أكبر عملية حديثة',
            '${biggest.title} بقيمة ${formatAmount(biggest.amount)}.',
            AppColors.accent),
      if (uncategorized != null)
        _InsightData(
            SolarIconsOutline.stars,
            'اقتراح تصنيف',
            'يمكن تصنيف «${uncategorized.title}» ضمن ${_suggestCategory(uncategorized.title)}.',
            AppColors.primary)
      else
        _InsightData(
            SolarIconsOutline.scanner,
            'قراءة الفاتورة',
            'امسح الفاتورة من قائمة المشتريات وراجع البيانات قبل الحفظ.',
            AppColors.primary),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final entry in insights.indexed) ...[
              if (entry.$1 > 0) const SizedBox(width: 10),
              SizedBox(
                width: 245,
                child: SoftCard(
                  onTap: entry.$2.title == 'قراءة الفاتورة'
                      ? () => Get.find<HomeNavigationController>().open(2)
                      : null,
                  padding: const EdgeInsets.all(15),
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconBadge(entry.$2.icon,
                            color: entry.$2.color, size: 39),
                        const SizedBox(height: 9),
                        Text(entry.$2.title,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text(entry.$2.message,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 10.5,
                                height: 1.35,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant)),
                      ]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.item});
  final _ActivityItem item;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        IconBadge(
            item.credit
                ? SolarIconsOutline.arrowLeftDown
                : SolarIconsOutline.arrowRightUp,
            color: AppColors.foreground(
                context, item.credit ? AppColors.success : AppColors.danger),
            size: 42),
        const SizedBox(width: 11),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text('${item.source} • ${formatDate(item.date)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 10.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant))
        ])),
        Text('${item.credit ? '+' : '-'} ${formatAmount(item.amount)}',
            style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.foreground(context,
                    item.credit ? AppColors.success : AppColors.danger),
                fontSize: 12))
      ]));
}

class _ActivityItem {
  const _ActivityItem(
      {required this.title,
      required this.source,
      required this.amount,
      required this.date,
      required this.credit});
  final String title;
  final String source;
  final double amount;
  final DateTime date;
  final bool credit;
}

class _InsightData {
  const _InsightData(this.icon, this.title, this.message, this.color);
  final IconData icon;
  final String title;
  final String message;
  final Color color;
}

String _suggestCategory(String title) {
  final value = title.toLowerCase();
  if (value.contains('وقود') || value.contains('بنزين')) return 'وقود';
  if (value.contains('إيجار')) return 'إيجار';
  if (value.contains('صيانة') || value.contains('تصليح')) return 'صيانة';
  if (value.contains('اشتراك') || value.contains('انترنت')) return 'اشتراكات';
  if (value.contains('طعام') ||
      value.contains('غداء') ||
      value.contains('عشاء')) {
    return 'طعام';
  }
  return 'مصروفات عامة';
}
