import 'package:flutter/foundation.dart';
import '../../core/widgets/desktop_detail_workspace.dart';
import '../treasury/fund_mesh.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/models/domain_models.dart';
import '../../core/finance/shared_fund.dart';
import '../../core/utils/financial_calculations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';
import '../treasury/treasury_page.dart';
import 'account_detail_page.dart';
import 'account_fund_selection.dart';
import 'accounts_fund_card.dart';
import 'accounts_stream_view.dart';
import 'desktop_account_grid.dart';
import 'desktop_financial_account_card.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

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
      if (isDesktopDashboard) {
        return DefaultTabController(
            length: 2,
            child: DesktopDetailWorkspace(
                title: 'إدارة الحسابات',
                section: 'الحسابات والصندوق',
                labels: const [
                  'الحسابات النشطة',
                  'الأرشيف'
                ],
                actions: [
                  FilledButton.icon(
                      onPressed: () =>
                          showCreateAccountDialog(context, repository, profile),
                      icon: const Icon(Icons.add),
                      label: const Text('حساب جديد')),
                  OutlinedButton.icon(
                      onPressed: () =>
                          _showArchivePicker(context, repository, profile),
                      icon: const Icon(Icons.archive_outlined),
                      label: const Text('أرشفة حساب'))
                ],
                pages: [
                  for (final archive in [false, true])
                    AccountsStreamView(
                        repository: repository,
                        profile: profile,
                        archived: archive,
                        onRetry: session.refreshProfile,
                        builder: (context, items) => items.isEmpty
                            ? Center(
                                child: Text(archive
                                    ? 'الأرشيف فارغ'
                                    : 'لا توجد حسابات نشطة'))
                            : SingleChildScrollView(
                                padding: const EdgeInsets.all(16),
                                child: DesktopAccountGrid(cards: [
                                  for (final a in items)
                                    AccountSummaryCard(
                                        key: ValueKey(a.id),
                                        account: a,
                                        currentUserUid: profile.uid,
                                        repository: repository,
                                        desktop: true,
                                        archived: archive,
                                        onTap: () {
                                          session.chooseAccount(a);
                                          Get.to(() =>
                                              AccountDetailPage(account: a));
                                        },
                                        onAction: (value) =>
                                            _handleAccountAction(
                                                context, repository, a, value,
                                                archived: archive)),
                                ])))
                ]));
      }
      final mobile = !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS);
      return Scaffold(
        appBar: AppBar(
            toolbarHeight: mobile ? 46 : null,
            title: const Text('الحسابات المالية'),
            actions: [
              if (mobile)
                IconButton(
                    tooltip: 'إضافة حساب جديد',
                    icon: const Icon(SolarIconsOutline.addCircle),
                    onPressed: () =>
                        showCreateAccountDialog(context, repository, profile)),
              IconButton(
                  tooltip: 'الأرشيف',
                  onPressed: () => Get.to(() => const AccountsArchivePage()),
                  icon: const Icon(SolarIconsOutline.archive)),
              const SizedBox(width: 8)
            ]),
        body: AccountsStreamView(
          repository: repository,
          profile: profile,
          onRetry: session.refreshProfile,
          builder: (context, accounts) {
            final active = selectAccountForFund(accounts, selectedId);
            return Column(
              children: [
                if (active != null || mobile)
                  AccountsFinanceOverview(
                    compact: mobile,
                    account: active,
                    currentUserUid: profile.uid,
                    fund: session.fundFor(active),
                    onOpenFund: active == null
                        ? null
                        : () {
                            session.chooseAccount(active);
                            Get.to(() => TreasuryPage(account: active));
                          },
                  ),
                Expanded(
                  child: AccountsListContent(
                    compact: mobile,
                    accounts: accounts,
                    currentUserUid: profile.uid,
                    onCreate: () => showCreateAccountDialog(
                      context,
                      repository,
                      profile,
                    ),
                    onOpenAccount: (account) {
                      session.chooseAccount(account);
                      Get.to(() => AccountDetailPage(account: account));
                    },
                    onAccountAction: (account, value) => _handleAccountAction(
                      context,
                      repository,
                      account,
                      value,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    });
  }
}

class AccountsArchivePage extends StatelessWidget {
  const AccountsArchivePage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = Get.find<SessionController>();
    final repository = Get.find<AppRepository>();
    return Obx(() {
      final profile = session.profile.value;
      if (profile == null) {
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      }
      return Scaffold(
        appBar: AppBar(title: const Text('أرشيف الحسابات')),
        body: Stack(
          fit: StackFit.expand,
          children: [
            AccountsStreamView(
              repository: repository,
              profile: profile,
              archived: true,
              onRetry: session.refreshProfile,
              builder: (context, archivedAccounts) {
                if (archivedAccounts.isEmpty) {
                  return const Padding(
                      padding: EdgeInsets.only(bottom: 100),
                      child: Center(
                          child: SingleChildScrollView(
                              child: EmptyState(
                        icon: SolarIconsOutline.box,
                        title: 'الأرشيف فارغ',
                        message:
                            'اختر حسابًا نشطًا من الزر أدناه لإضافته إلى الأرشيف.',
                      ))));
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 112),
                  itemCount: archivedAccounts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (context, index) => AccountSummaryCard(
                    account: archivedAccounts[index],
                    currentUserUid: profile.uid,
                    archived: true,
                    onTap: () {
                      session.chooseAccount(archivedAccounts[index]);
                      Get.to(() =>
                          AccountDetailPage(account: archivedAccounts[index]));
                    },
                    onAction: (value) => _handleAccountAction(
                      context,
                      repository,
                      archivedAccounts[index],
                      value,
                      archived: true,
                    ),
                  ),
                );
              },
            ),
            PositionedDirectional(
              start: 20,
              end: 20,
              bottom: 18 + MediaQuery.paddingOf(context).bottom,
              child: SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: () => _showArchivePicker(
                    context,
                    repository,
                    profile,
                  ),
                  icon: const Icon(SolarIconsOutline.archive),
                  label: const Text('إضافة إلى الأرشيف'),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class AccountsFinanceOverview extends StatelessWidget {
  const AccountsFinanceOverview({
    super.key,
    this.compact = false,
    this.desktop = false,
    required this.account,
    required this.currentUserUid,
    required this.fund,
    required this.onOpenFund,
  });

  final bool compact, desktop;
  final FinancialAccount? account;
  final String currentUserUid;
  final Stream<SharedFund?> fund;
  final VoidCallback? onOpenFund;

  @override
  Widget build(BuildContext context) => StreamBuilder<SharedFund?>(
        key: ValueKey((currentUserUid, account?.id, account?.summaryClosed)),
        stream: fund,
        builder: (context, snapshot) {
          final received = snapshot.data?.total;
          final active = account;
          // Only an owner may see the full expense total for this account.
          final expenses =
              active?.ownerUid == currentUserUid ? active!.totalExpenses : null;
          final remaining = snapshot.data?.balance ??
              (received == null || expenses == null
                  ? null
                  : calculateFundSummary(
                      receivedAdvancesTotal: received,
                      expensesTotal: expenses));
          final card = AccountsFundCard(
            compact: compact,
            desktop: desktop,
            accountName: snapshot.hasError
                ? 'تعذّر تحميل سلف الصندوق'
                : active?.name ?? 'لا يوجد حساب نشط',
            balance: received,
            expenses: expenses,
            remaining: remaining,
            onOpen: onOpenFund,
          );
          if (desktop) return card;
          return Padding(
            padding: EdgeInsets.fromLTRB(14, compact ? 0 : 8, 14, 4),
            child: card,
          );
        },
      );
}

class AccountsListContent extends StatelessWidget {
  const AccountsListContent({
    super.key,
    this.compact = false,
    required this.accounts,
    required this.currentUserUid,
    required this.onCreate,
    required this.onOpenAccount,
    required this.onAccountAction,
  });

  final bool compact;
  final List<FinancialAccount> accounts;
  final String currentUserUid;
  final VoidCallback onCreate;
  final ValueChanged<FinancialAccount> onOpenAccount;
  final void Function(FinancialAccount account, String value) onAccountAction;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          ListView.separated(
            padding: EdgeInsets.fromLTRB(20, 10, 20, compact ? 112 : 184),
            itemCount: accounts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              final account = accounts[index];
              return AccountSummaryCard(
                key: ValueKey(account.id),
                compact: compact,
                account: account,
                currentUserUid: currentUserUid,
                onTap: () => onOpenAccount(account),
                onAction: (value) => onAccountAction(account, value),
              );
            },
          ),
          if (!compact)
            PositionedDirectional(
              start: 20,
              end: 20,
              bottom: 96,
              child: SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: onCreate,
                  icon: const Icon(SolarIconsOutline.addCircle),
                  label: const Text('إضافة حساب جديد'),
                ),
              ),
            ),
        ],
      );
}

class AccountSummaryCard extends StatefulWidget {
  const AccountSummaryCard(
      {super.key,
      this.compact = false,
      this.desktop = false,
      this.repository,
      required this.account,
      required this.currentUserUid,
      required this.onTap,
      this.onAction,
      this.archived = false});
  final bool compact, desktop;
  final AppRepository? repository;
  final FinancialAccount account;
  final String currentUserUid;
  final VoidCallback onTap;
  final ValueChanged<String>? onAction;
  final bool archived;
  @override
  State<AccountSummaryCard> createState() => _AccountSummaryCardState();
}

class _AccountSummaryCardState extends State<AccountSummaryCard> {
  bool _amountVisible = true;
  bool get _canManage => widget.account.ownerUid == widget.currentUserUid;
  late Stream<List<ClientAccountSummary>> _summaries;
  void _subscribeSummaries() {
    final repository = widget.repository ??
        (Get.isRegistered<AppRepository>() ? Get.find<AppRepository>() : null);
    _summaries = (_canManage
            ? repository?.watchAccountClientSummaries(widget.account)
            : null) ??
        Stream.value(const <ClientAccountSummary>[]);
  }

  @override
  void initState() {
    super.initState();
    _subscribeSummaries();
  }

  @override
  void didUpdateWidget(covariant AccountSummaryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account.id != widget.account.id ||
        oldWidget.account.ownerUid != widget.account.ownerUid ||
        oldWidget.currentUserUid != widget.currentUserUid ||
        oldWidget.repository != widget.repository) {
      _subscribeSummaries();
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = widget.account;
    final repository = widget.repository ??
        (Get.isRegistered<AppRepository>() ? Get.find<AppRepository>() : null);
    if (!widget.desktop &&
        _canManage &&
        repository != null &&
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      return ValueListenableBuilder(
        valueListenable: repository.sendingDeletions,
        child: _buildCard(context),
        builder: (context, sending, child) =>
            sending.contains((uid: widget.currentUserUid, id: account.id))
                ? Card(
                    child: ListTile(
                        leading: const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                        title: Text(account.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: const Text('جارٍ إرسال طلب الحذف…')))
                : child!,
      );
    }
    return _buildCard(context);
  }

  Widget _buildCard(BuildContext context) {
    final account = widget.account;
    final ownerName = account.ownerName.trim().isEmpty
        ? 'صاحب الحساب'
        : account.ownerName.trim();
    return StreamBuilder<List<ClientAccountSummary>>(
      key: ValueKey((
        account.id,
        account.ownerUid,
        widget.currentUserUid,
        widget.repository
      )),
      stream: _summaries,
      builder: (context, summaries) {
        final distributed = summaries.data
            ?.fold<double>(0, (sum, client) => sum + client.advancesTotal);
        final remaining = summaries.data
            ?.fold<double>(0, (sum, client) => sum + client.remainingBalance);
        if (widget.desktop) {
          return DesktopFinancialAccountCard(
            account: account,
            archived: widget.archived,
            amounts: _canManage
                ? (
                    expenses: account.totalExpenses,
                    distributed: distributed,
                    remaining: remaining,
                  )
                : null,
            onOpen: widget.onTap,
            menu: _canManage && widget.onAction != null
                ? PopupMenuButton<String>(
                    tooltip: 'خيارات الحساب',
                    onSelected: widget.onAction,
                    itemBuilder: (_) => _menuItems())
                : null,
          );
        }
        final privacyButton = IconButton(
            tooltip: _amountVisible ? 'إخفاء الأرقام' : 'إظهار الأرقام',
            onPressed: () => setState(() => _amountVisible = !_amountVisible),
            icon: Icon(
                _amountVisible
                    ? SolarIconsOutline.eye
                    : SolarIconsOutline.eyeClosed,
                color: Colors.white70,
                size: 21));
        return Container(
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: Colors.white.withValues(alpha: .12)),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black26, blurRadius: 14, offset: Offset(0, 5))
              ]),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: FundMesh(
                child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 15),
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(SolarIconsOutline.buildings,
                              color: Colors.white70, size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text(account.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800))),
                          const SizedBox(width: 8),
                          Text(widget.archived ? 'مؤرشف' : 'نشط',
                              style: const TextStyle(
                                  color: Colors.white60, fontSize: 10)),
                          if (_canManage && widget.compact) privacyButton,
                          if (_canManage)
                            PopupMenuButton<String>(
                                icon: const Icon(SolarIconsOutline.menuDots,
                                    color: Colors.white70, size: 22),
                                tooltip: 'خيارات الحساب',
                                onSelected: widget.onAction,
                                itemBuilder: (_) => _menuItems()),
                        ]),
                        Text('تاريخ الإنشاء: ${formatDate(account.createdAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white60, fontSize: 10)),
                        if (account.description.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(account.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 11)),
                        ],
                        const SizedBox(height: 14),
                        if (_canManage && !widget.compact)
                          Row(children: [
                            Expanded(
                                child: _CompactAccountAmount(
                                    compact: widget.compact,
                                    label: 'مجموع المصاريف',
                                    value: _amountVisible
                                        ? formatAmount(account.totalExpenses)
                                        : '••••••',
                                    color: Colors.white)),
                            privacyButton,
                          ]),
                        if (_canManage) ...[
                          if (!widget.compact) const SizedBox(height: 12),
                          Row(children: [
                            if (widget.compact) ...[
                              Expanded(
                                  child: _CompactAccountAmount(
                                      compact: widget.compact,
                                      label: 'مجموع المصاريف',
                                      value: _amountVisible
                                          ? formatAmount(account.totalExpenses)
                                          : '••••••',
                                      color: Colors.white)),
                              const SizedBox(width: 8)
                            ],
                            Expanded(
                                child: _CompactAccountAmount(
                                    compact: widget.compact,
                                    label: 'السلف الموزعة',
                                    value: !_amountVisible
                                        ? '••••'
                                        : distributed == null
                                            ? '—'
                                            : formatAmount(distributed),
                                    color: Colors.white)),
                            SizedBox(width: widget.compact ? 8 : 20),
                            Expanded(
                                child: _CompactAccountAmount(
                                    compact: widget.compact,
                                    label: 'المتبقي لدى العملاء',
                                    value: !_amountVisible
                                        ? '••••'
                                        : remaining == null
                                            ? '—'
                                            : formatAmount(remaining),
                                    color: remaining != null && remaining < 0
                                        ? AppColors.dangerLight
                                        : Colors.white)),
                          ]),
                        ] else
                          Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('منشئ الحساب',
                                    style: TextStyle(
                                        color: Colors.white60, fontSize: 10)),
                                const SizedBox(height: 4),
                                Text(ownerName,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700)),
                              ]),
                      ]),
                ),
              ),
            )),
          ),
        );
      },
    );
  }

  List<PopupMenuEntry<String>> _menuItems() => [
        if (!widget.archived)
          const PopupMenuItem(
              value: 'edit',
              child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(SolarIconsOutline.pen),
                  title: Text('تعديل الحساب'))),
        PopupMenuItem(
            value: 'archive',
            child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(widget.archived
                    ? SolarIconsOutline.archiveUp
                    : SolarIconsOutline.archive),
                title: Text(
                    widget.archived ? 'استعادة الحساب' : 'نقل إلى الأرشيف'))),
        const PopupMenuItem(
            value: 'delete',
            child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(SolarIconsOutline.trashBinMinimalistic,
                    color: AppColors.danger),
                title: Text('حذف الحساب',
                    style: TextStyle(color: AppColors.danger)))),
      ];
}

Future<void> showCreateAccountDialog(
  BuildContext context,
  AppRepository repository,
  AppUserProfile profile,
) async {
  final draft = await showAppBottomSheet<_AccountDraft>(
    context: context,
    builder: (_) => const _AccountFormDialog(),
  );
  if (draft == null) return;
  try {
    await repository.createAccount(
      draft.name,
      draft.description,
      ownerName: profile.name,
    );
    showSuccess('تم إنشاء الحساب المالي');
  } catch (error) {
    showFailure(error);
  }
}

Future<void> _handleAccountAction(
  BuildContext context,
  AppRepository repository,
  FinancialAccount account,
  String value, {
  bool archived = false,
}) async {
  if (value == 'edit') {
    final draft = await showAppBottomSheet<_AccountDraft>(
      context: context,
      builder: (_) => _AccountFormDialog(account: account),
    );
    if (draft == null) return;
    try {
      await repository.updateAccount(
        accountId: account.id,
        name: draft.name,
        description: draft.description,
      );
      showSuccess('تم تحديث الحساب');
    } catch (error) {
      showFailure(error);
    }
    return;
  }
  if (value == 'archive') {
    try {
      await repository.archiveAccount(account.id, !archived);
      showSuccess(
        archived ? 'تمت استعادة الحساب' : 'تم نقل الحساب إلى الأرشيف',
      );
    } catch (error) {
      showFailure(error);
    }
    return;
  }

  final confirmed = await confirmAction(
    title: 'حذف الحساب المالي؟',
    message:
        'هل أنت متأكد من حذف «${account.name}» وجميع بياناته وصوره؟ لا يمكن التراجع عن الحذف.',
    confirmLabel: 'نعم، حذف',
    danger: true,
  );
  if (confirmed != true) return;
  try {
    if (!context.mounted) return;
    final complete = await repository.deleteAccount(account.id);
    if (repository.currentUser?.uid != account.ownerUid) return;
    showSuccess(complete
        ? 'تم حذف الحساب ومتعلقاته'
        : 'تم قبول طلب الحذف. يستمر حذف البيانات والصور في الخلفية.');
  } catch (error) {
    showFailure(error);
  }
}

class _AccountDraft {
  const _AccountDraft(this.name, this.description);
  final String name;
  final String description;
}

class _AccountFormDialog extends StatefulWidget {
  const _AccountFormDialog({this.account});
  final FinancialAccount? account;

  @override
  State<_AccountFormDialog> createState() => _AccountFormDialogState();
}

class _AccountFormDialogState extends State<_AccountFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.account?.name ?? '');
    _descriptionController = TextEditingController(
      text: widget.account?.description ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'أدخل اسم الحساب');
      return;
    }
    Navigator.of(context).pop(
      _AccountDraft(name, _descriptionController.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.account != null;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            editing ? 'تعديل الحساب' : 'حساب مالي جديد',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _nameController,
            autofocus: true,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'اسم الحساب',
              prefixIcon: const Icon(SolarIconsOutline.wallet),
              errorText: _errorText,
            ),
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descriptionController,
            decoration: const InputDecoration(
              labelText: 'وصف اختياري',
              prefixIcon: Icon(SolarIconsOutline.notes),
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('إلغاء'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(editing ? 'حفظ التغييرات' : 'إنشاء'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _showArchivePicker(
  BuildContext context,
  AppRepository repository,
  AppUserProfile profile,
) async {
  final active = await repository.watchAccounts(profile).first;
  final manageable =
      active.where((account) => account.ownerUid == profile.uid).toList();
  if (!context.mounted) return;
  if (manageable.isEmpty) {
    showFailure('لا يوجد حساب نشط تملكه لإضافته إلى الأرشيف');
    return;
  }
  final selected = await showAppBottomSheet<FinancialAccount>(
    context: context,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('إضافة حساب إلى الأرشيف',
              style: Theme.of(sheetContext).textTheme.titleLarge),
          const SizedBox(height: 14),
          ...manageable.map(
            (account) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const IconBadge(SolarIconsOutline.wallet),
              title: Text(account.name),
              subtitle: Text(formatDate(account.createdAt)),
              trailing: const Icon(SolarIconsOutline.altArrowLeft),
              onTap: () => Navigator.of(sheetContext).pop(account),
            ),
          ),
        ],
      ),
    ),
  );
  if (selected == null) return;
  try {
    await repository.archiveAccount(selected.id, true);
    showSuccess('تمت إضافة الحساب إلى الأرشيف');
  } catch (error) {
    showFailure(error);
  }
}

class _CompactAccountAmount extends StatelessWidget {
  const _CompactAccountAmount(
      {required this.compact,
      required this.label,
      required this.value,
      required this.color});
  final String label, value;
  final Color color;
  final bool compact;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            height: compact ? MediaQuery.textScalerOf(context).scale(16) : null,
            width: double.infinity,
            child: FittedBox(
                alignment: AlignmentDirectional.centerStart,
                fit: BoxFit.scaleDown,
                child: Text(label,
                    maxLines: 1,
                    style:
                        const TextStyle(color: Colors.white60, fontSize: 10)))),
        const SizedBox(height: 5),
        SizedBox(
            height: compact ? MediaQuery.textScalerOf(context).scale(23) : null,
            width: double.infinity,
            child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(value,
                    maxLines: 1,
                    style: TextStyle(
                        color: color,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)))),
      ]);
}
