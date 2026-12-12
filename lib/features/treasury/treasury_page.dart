import '../../core/widgets/desktop_detail_workspace.dart';
import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/models/domain_models.dart';
import '../../core/finance/shared_fund.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import 'treasury_overview.dart';
import 'treasury_action_dock.dart';
import '../reports/expense_summary_page.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';
import 'received_advance_dialog.dart';

class TreasuryPage extends StatefulWidget {
  const TreasuryPage({super.key, required this.account});
  final FinancialAccount account;

  @override
  State<TreasuryPage> createState() => _TreasuryPageState();
}

class _TreasuryPageState extends State<TreasuryPage> {
  late FinancialAccount account = widget.account;
  int historyTab = 0;
  @override
  Widget build(BuildContext context) {
    final repository = Get.find<AppRepository>();
    final session = Get.find<SessionController>();
    final profile = session.profile.value!;
    final body = _OwnerTreasuryView(
      key: ValueKey(account.id),
      account: account,
      repository: repository,
      memberUid: profile.uid,
      historyTab: historyTab,
      onHistoryTabChanged: (value) => historyTab = value,
      onAccountSelected: (value) => setState(() => account = value),
    );
    if (isDesktopDashboard) {
      return Scaffold(backgroundColor: AppColors.darkBackground, body: body);
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
            AppColors.primary,
            AppColors.headerGlow,
            AppColors.darkBackground,
            AppColors.darkBackground
          ],
              stops: [
            0,
            .16,
            .38,
            1
          ])),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
            backgroundColor: Colors.transparent,
            title: Text('الصندوق المالي • ${account.name}',
                maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: body,
      ),
    );
  }
}

class _OwnerTreasuryView extends StatelessWidget {
  const _OwnerTreasuryView({
    super.key,
    required this.historyTab,
    required this.onHistoryTabChanged,
    required this.onAccountSelected,
    required this.account,
    required this.repository,
    required this.memberUid,
  });

  final FinancialAccount account;
  final AppRepository repository;
  final String memberUid;
  final int historyTab;
  final ValueChanged<int> onHistoryTabChanged;
  final ValueChanged<FinancialAccount> onAccountSelected;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<TreasuryRecord>>(
        stream: repository.watchTreasuries(
          account.id,
          ownerUid: memberUid,
        ),
        builder: (context, treasurySnapshot) {
          final treasuries = treasurySnapshot.data ?? const <TreasuryRecord>[];
          final treasury = treasuries.isEmpty ? null : treasuries.first;
          if (treasury == null) {
            final empty = EmptyState(
              icon: SolarIconsOutline.safe2,
              title: 'الصندوق غير مهيأ',
              message: 'هيّئ الصندوق الرئيسي لهذا الحساب للبدء.',
              actionLabel: 'تهيئة الصندوق',
              onAction: () async {
                await repository.createTreasury(
                  account.id,
                  'الصندوق الرئيسي',
                );
                showSuccess('تمت تهيئة الصندوق الرئيسي');
              },
            );
            if (isDesktopDashboard) {
              return Scaffold(
                  appBar: AppBar(title: Text(account.name)),
                  body: Center(
                      child: treasurySnapshot.connectionState ==
                              ConnectionState.waiting
                          ? const CircularProgressIndicator()
                          : empty));
            }
            return empty;
          }
          return StreamBuilder<SharedFund?>(
            key: ValueKey(account.id),
            stream: Get.find<SessionController>().fundFor(account),
            builder: (context, advancesSnapshot) {
              final fund = advancesSnapshot.data;
              if (advancesSnapshot.hasError) {
                return const Center(child: Text('تعذّر تحميل سلف الصندوق'));
              }
              if (fund == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return StreamBuilder<List<MoneyOperation>>(
                stream: repository.watchAdvances(
                  account.id,
                  createdByUid: memberUid,
                ),
                builder: (context, grantedSnapshot) {
                  final receivedAdvances = fund.incoming;
                  final receivedTotal = fund.total;
                  final grantedAdvances =
                      grantedSnapshot.data ?? const <MoneyOperation>[];
                  final grantedTotal = grantedAdvances.fold<double>(
                    0,
                    (sum, item) => sum + item.amount,
                  );
                  if (isDesktopDashboard) {
                    return DefaultTabController(
                        length: 2,
                        child: DesktopDetailWorkspace(
                            title: account.name,
                            section: 'الصندوق',
                            labels: const ['الحركات المالية', 'خلاصة الصرفيات'],
                            summary: TreasuryOverview(
                                balance: treasury.balance,
                                received: receivedTotal,
                                granted: grantedTotal),
                            actions: [
                              FilledButton.icon(
                                  onPressed: () => showAddReceivedAdvanceDialog(
                                      context: context,
                                      account: account,
                                      repository: repository),
                                  icon: const Icon(Icons.add),
                                  label: const Text('سلفة مستلمة')),
                              OutlinedButton.icon(
                                  onPressed: () =>
                                      _transfer(context, repository, treasury),
                                  icon: const Icon(Icons.swap_horiz),
                                  label: const Text('ترحيل إلى المحفظة'))
                            ],
                            pages: [
                              ListView(
                                  padding: const EdgeInsets.all(16),
                                  children: [
                                    _TransactionHistory(
                                        initialTab: historyTab,
                                        onTabChanged: onHistoryTabChanged,
                                        onAccountSelected: onAccountSelected,
                                        account: account,
                                        incoming: receivedAdvances,
                                        outgoing: grantedAdvances,
                                        canManage: true)
                                  ]),
                              ListView(
                                  padding: const EdgeInsets.all(16),
                                  children: [
                                    ExpenseSummaryPage(
                                        key: ValueKey(account.id),
                                        initialAccount: account,
                                        onAccountSelected: onAccountSelected,
                                        embedded: true)
                                  ])
                            ]));
                  }
                  return Column(children: [
                    Expanded(
                        child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      children: [
                        TreasuryOverview(
                          balance: treasury.balance,
                          received: receivedTotal,
                          granted: grantedTotal,
                        ),
                        const SizedBox(height: 30),
                        Text(
                          'الحركات المالية',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 14),
                        _TransactionHistory(
                          initialTab: historyTab,
                          onTabChanged: onHistoryTabChanged,
                          onAccountSelected: onAccountSelected,
                          account: account,
                          incoming: receivedAdvances,
                          outgoing: grantedAdvances,
                          canManage: !treasury.summarySettled,
                        ),
                      ],
                    )),
                    if (!treasury.summarySettled)
                      TreasuryActionDock(
                        onAdd: () => showAddReceivedAdvanceDialog(
                            context: context,
                            account: account,
                            repository: repository),
                        onTransfer: () =>
                            _transfer(context, repository, treasury),
                      ),
                  ]);
                },
              );
            },
          );
        },
      );

  Future<void> _transfer(
    BuildContext context,
    AppRepository repository,
    TreasuryRecord treasury,
  ) async {
    final value = await showTransferAmountDialog(context,
        title: 'ترحيل من صندوق ${account.name} إلى المحفظة');
    if (value == null) return;
    try {
      await repository.transferTreasuryWallet(
        accountId: account.id,
        treasuryId: treasury.id,
        amount: value,
        toWallet: true,
      );
      showSuccess('تم الترحيل إلى المحفظة');
    } catch (error) {
      showFailure(error);
    }
  }
}

class _TransactionHistory extends StatefulWidget {
  const _TransactionHistory({
    required this.initialTab,
    required this.onTabChanged,
    required this.onAccountSelected,
    required this.account,
    required this.incoming,
    required this.outgoing,
    required this.canManage,
  });
  final FinancialAccount account;
  final List<FundEntry> incoming;
  final List<MoneyOperation> outgoing;
  final bool canManage;
  final int initialTab;
  final ValueChanged<int> onTabChanged;
  final ValueChanged<FinancialAccount> onAccountSelected;

  @override
  State<_TransactionHistory> createState() => _TransactionHistoryState();
}

class _TransactionHistoryState extends State<_TransactionHistory> {
  late int _tab = widget.initialTab;
  void _selectTab(int value) {
    setState(() => _tab = value);
    widget.onTabChanged(value);
  }

  bool get _incoming => _tab == 0;

  @override
  Widget build(BuildContext context) {
    final items = _incoming
        ? widget.incoming
        : widget.outgoing
            .map((item) => (accountId: widget.account.id, advance: item));
    return Column(
      children: [
        Container(
          height: 52,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Row(
            children: [
              Expanded(
                child: _TransactionTab(
                  label: 'الواردة',
                  selected: _tab == 0,
                  onTap: () => _selectTab(0),
                ),
              ),
              Expanded(
                child: _TransactionTab(
                  label: 'الصادرة',
                  selected: _tab == 1,
                  onTap: () => _selectTab(1),
                ),
              ),
              if (!isDesktopDashboard)
                Expanded(
                    child: _TransactionTab(
                        label: 'خلاصة الصرفيات',
                        selected: _tab == 2,
                        onTap: () => _selectTab(2))),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_tab == 2)
          ExpenseSummaryPage(
              key: ValueKey(widget.account.id),
              initialAccount: widget.account,
              onAccountSelected: widget.onAccountSelected,
              embedded: true)
        else if (items.isEmpty)
          SoftCard(
            child: EmptyState(
              icon: _incoming
                  ? SolarIconsOutline.arrowLeftDown
                  : SolarIconsOutline.arrowRightUp,
              title: _incoming ? 'لا توجد حركات واردة' : 'لا توجد حركات صادرة',
              message: _incoming
                  ? 'ستظهر هنا السلف المستلمة مع اسم الشخص والتاريخ.'
                  : 'ستظهر هنا السلف الممنوحة للعملاء مع التاريخ.',
            ),
          )
        else
          SoftCard(
            child: Column(
              children: items.take(30).map((entry) {
                final item = entry.advance;
                final incoming = _incoming;
                final currentUid =
                    Get.find<SessionController>().profile.value!.uid;
                final canEditItem = widget.canManage &&
                    item.category != "fund_transfer" &&
                    item.createdByUid == currentUid;
                return _RecordTile(
                  icon: incoming
                      ? SolarIconsOutline.arrowLeftDown
                      : SolarIconsOutline.arrowRightUp,
                  color: incoming ? AppColors.secondary : AppColors.danger,
                  title: item.title,
                  subtitle: '${item.source} • ${formatDate(item.date)}',
                  amount: item.amount,
                  prefix: incoming ? '+' : '-',
                  onEdit: canEditItem ? () => _editAdvance(entry) : null,
                  onDelete: canEditItem ? () => _deleteAdvance(entry) : null,
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  Future<void> _editAdvance(FundEntry entry) async {
    final item = entry.advance;
    final input = await showReceivedAdvanceInputDialog(
      context,
      initial: ReceivedAdvanceInput(
        source: item.source,
        amount: item.amount,
        date: item.date,
      ),
      title: _incoming ? 'تعديل السلفة المستلمة' : 'تعديل السلفة الممنوحة',
      sourceLabel: _incoming ? 'اسم الشخص أو المصدر' : 'المصدر أو الملاحظة',
      submitLabel: 'حفظ التعديل',
    );
    if (input == null) return;
    try {
      await Get.find<AppRepository>().updateAdvance(
        accountId: entry.accountId,
        advance: item,
        personOrSource: input.source,
        amount: input.amount,
        date: input.date,
      );
      showSuccess('تم تعديل السلفة وتحديث رصيد الصندوق');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _deleteAdvance(FundEntry entry) async {
    final item = entry.advance;
    final confirmed = await confirmAction(
      title: 'حذف السلفة؟',
      message:
          'سيتم حذف هذه السلفة وتحديث رصيد الصندوق بما يتوافق مع اتجاه الحركة.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await Get.find<AppRepository>().deleteAdvance(
        accountId: entry.accountId,
        advance: item,
      );
      showSuccess('تم حذف السلفة وتحديث رصيد الصندوق');
    } catch (error) {
      showFailure(error);
    }
  }
}

class _TransactionTab extends StatelessWidget {
  const _TransactionTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? (dark ? AppColors.primary : AppColors.navy)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .13),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected
                        ? Colors.white
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ))),
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.prefix,
    this.onEdit,
    this.onDelete,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final double amount;
  final String prefix;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            IconBadge(icon, color: color, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.outline,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$prefix ${formatAmount(amount)}',
                  style: TextStyle(color: color, fontWeight: FontWeight.w800),
                ),
                if (onEdit != null || onDelete != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'تعديل',
                        visualDensity: VisualDensity.compact,
                        onPressed: onEdit,
                        icon: const Icon(SolarIconsOutline.pen, size: 24),
                      ),
                      IconButton(
                        tooltip: 'حذف',
                        visualDensity: VisualDensity.compact,
                        onPressed: onDelete,
                        icon: const Icon(SolarIconsOutline.trashBinMinimalistic,
                            size: 24),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      );
}
