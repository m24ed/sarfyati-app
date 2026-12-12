import 'package:solar_icons/solar_icons.dart';
import '../../core/widgets/desktop_detail_workspace.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/models/domain_models.dart';
import '../../core/finance/shared_fund.dart';
import '../../core/services/pdf_export_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/financial_calculations.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/pdf_preview_page.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';

class ExpenseSummaryPage extends StatefulWidget {
  const ExpenseSummaryPage(
      {super.key,
      this.initialAccount,
      this.embedded = false,
      this.onAccountSelected});
  final ValueChanged<FinancialAccount>? onAccountSelected;
  final FinancialAccount? initialAccount;
  final bool embedded;

  @override
  State<ExpenseSummaryPage> createState() => _ExpenseSummaryPageState();
}

class _ExpenseSummaryPageState extends State<ExpenseSummaryPage> {
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    final session = Get.find<SessionController>();
    _selectedId = widget.initialAccount?.id ?? session.activeAccountId;
  }

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<AppRepository>();
    final session = Get.find<SessionController>();
    final profile = session.profile.value!;
    final content = StreamBuilder<List<FinancialAccount>>(
      stream: repository.watchAccounts(profile),
      builder: (context, snapshot) {
        final owned = (snapshot.data ?? const <FinancialAccount>[])
            .where((account) =>
                account.ownerUid == profile.uid && !account.archived)
            .toList();
        if (owned.isEmpty) {
          return const EmptyState(
            icon: SolarIconsOutline.calculator,
            title: 'لا يوجد حساب تملكه',
            message: 'خلاصة الصرفيات متاحة لمنشئ الحساب المالي فقط.',
          );
        }
        FinancialAccount? selected;
        for (final account in owned) {
          if (account.id == _selectedId) selected = account;
        }
        selected ??= owned.first;
        final account = selected;
        if (_selectedId != account.id) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() => _selectedId = account.id);
            Get.find<SessionController>()
                .rememberExpenseSummaryAccount(account.id);
          });
        }
        return StreamBuilder<SharedFund?>(
          key: ValueKey(account.id),
          stream: Get.find<SessionController>().fundFor(account),
          builder: (context, receivedSnapshot) {
            final fund = receivedSnapshot.data;
            if (receivedSnapshot.hasError) {
              return const Center(child: Text('تعذّر تحميل سلف الصندوق'));
            }
            if (fund == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return StreamBuilder<List<ExpenseListRecord>>(
              key: ValueKey(account.id),
              stream: repository.watchLists(
                account.id,
                profile,
                kind: ListKind.regular,
                isAccountOwner: true,
              ),
              builder: (context, listsSnapshot) {
                if (listsSnapshot.hasError) {
                  return const Center(child: Text('تعذّر تحميل مصاريف الحساب'));
                }
                final lists = listsSnapshot.data;
                if (lists == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final expensesTotal = account.summaryExpenses ??
                    calculateAccountExpensesTotal(lists);
                final receivedAdvancesTotal =
                    account.summaryReceived ?? fund.received;
                final currentResult = calculateFundSummary(
                  receivedAdvancesTotal: receivedAdvancesTotal,
                  expensesTotal: expensesTotal,
                );
                final result = account.summaryClosed
                    ? account.finalSummary ?? currentResult
                    : currentResult;
                return StreamBuilder<List<ClientAccountSummary>>(
                  stream: repository.watchAccountClientSummaries(account),
                  builder: (context, clientsSnapshot) {
                    final clients =
                        clientsSnapshot.data ?? const <ClientAccountSummary>[];
                    return ListView(
                      shrinkWrap: widget.embedded,
                      physics: widget.embedded
                          ? const NeverScrollableScrollPhysics()
                          : null,
                      padding: widget.embedded
                          ? EdgeInsets.zero
                          : const EdgeInsets.fromLTRB(20, 8, 20, 36),
                      children: [
                        ...[
                          _AccountSelector(
                              account: account,
                              onTap: () => _selectAccount(owned, account.id)),
                          const SizedBox(height: 20),
                        ],
                        _SummaryHero(
                          account: account,
                          receivedAdvances: receivedAdvancesTotal,
                          expenses: expensesTotal,
                          result: result,
                        ),
                        const SizedBox(height: 24),
                        _ClientBalancesSection(
                          clients: clients,
                          loading: clientsSnapshot.connectionState ==
                              ConnectionState.waiting,
                        ),
                        const SizedBox(height: 20),
                        if (session.mobileFund)
                          ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('رصيد الصندوق الفعلي'),
                              trailing: Text(fund.balance == null
                                  ? '—'
                                  : formatAmount(fund.balance!))),
                        if (account.summaryClosed)
                          SoftCard(
                            color:
                                AppColors.secondaryText.withValues(alpha: .12),
                            child: Row(
                              children: [
                                const IconBadge(SolarIconsOutline.lock,
                                    color: AppColors.secondaryText),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text('تم إغلاق خلاصة هذا الحساب',
                                          style: TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      if (account.summaryClosedAt != null)
                                        Text(formatDate(
                                            account.summaryClosedAt!)),
                                      if (session.mobileFund &&
                                          (fund.balance ?? 0) > 0)
                                        OutlinedButton.icon(
                                            icon: const Icon(
                                                Icons.swap_horiz_rounded),
                                            label: const Text('إدارة المتبقي'),
                                            onPressed: () => _manageFund(
                                                repository,
                                                account,
                                                result,
                                                receivedAdvancesTotal,
                                                expensesTotal,
                                                owned,
                                                fund.balance)),
                                      if (account.fundDisposition == 'transfer')
                                        Text(
                                            'تم ترحيل المتبقي إلى ${account.fundDestinationName}'),
                                      if (account.fundDisposition == 'reset')
                                        const Text('تم تصفير المتبقي'),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          SoftCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('إغلاق الحساب المالي',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w700)),
                                const SizedBox(height: 7),
                                Text(
                                  'عند الإغلاق تُحفظ النتيجة الحالية نهائيًا، ولن تتمكن من إجراء خلاصة جديدة لهذا الحساب.',
                                  style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.outline,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () => _manageFund(
                                      repository,
                                      account,
                                      result,
                                      receivedAdvancesTotal,
                                      expensesTotal,
                                      owned,
                                      fund.balance,
                                    ),
                                    icon: const Icon(SolarIconsOutline.lock),
                                    label: const Text(
                                        'اعتماد الخلاصة وإغلاق الحساب'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 54,
                          child: FilledButton.icon(
                            onPressed: () => _exportPdf(
                              account,
                              receivedAdvancesTotal,
                              expensesTotal,
                              lists,
                            ),
                            icon: const Icon(SolarIconsOutline.fileDownload),
                            label: const Text('استخراج PDF عربي'),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
    if (widget.embedded) return content;
    if (isDesktopDashboard) {
      return DesktopFeaturePage(
        title: 'خلاصة الصرفيات',
        section: 'التخطيط والتقارير',
        body: content,
      );
    }
    return Scaffold(
        appBar: AppBar(title: const Text('خلاصة الصرفيات')), body: content);
  }

  Future<void> _selectAccount(
      List<FinancialAccount> accounts, String currentId) async {
    final mobile = Get.find<SessionController>().mobileFund;
    final selected = await showAppBottomSheet<FinancialAccount>(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('اختيار الحساب المالي',
                style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 12),
            ...accounts.map(
              (account) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: IconBadge(account.summaryClosed
                    ? SolarIconsOutline.lock
                    : SolarIconsOutline.wallet),
                title: Text(account.name),
                subtitle: account.summaryClosed
                    ? const Text('مغلق')
                    : !mobile || account.id == currentId
                        ? const Text('نشط')
                        : null,
                trailing: mobile && account.id == currentId
                    ? Icon(Icons.check_circle_rounded,
                        color: Theme.of(sheetContext).colorScheme.primary)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(account),
              ),
            ),
          ],
        ),
      ),
    );
    if (selected != null) {
      if (!mounted) return;
      setState(() => _selectedId = selected.id);
      Get.find<SessionController>().chooseAccount(selected);
      widget.onAccountSelected?.call(selected);
    }
  }

  Future<void> _manageFund(
    AppRepository repository,
    FinancialAccount account,
    double result,
    double received,
    double expenses,
    List<FinancialAccount> owned,
    double? balance,
  ) async {
    final mobile = Get.find<SessionController>().mobileFund;
    if (mobile && balance == null) {
      showFailure(Exception('تعذّر تحديد رصيد صندوق واحد لهذا الحساب'));
      return;
    }
    final closing = !account.summaryClosed;
    final amount = balance ?? 0;
    FinancialAccount? destination;
    var disposition = FundDisposition.keep;
    if (mobile && amount > 0) {
      final choice = await showDialog<
          ({FundDisposition action, FinancialAccount? target})>(
        context: context,
        builder: (dialog) => SimpleDialog(
          title: Text('رصيد الصندوق ${formatAmount(amount)}'),
          children: [
            if (closing)
              SimpleDialogOption(
                  onPressed: () => Navigator.pop(
                      dialog, (action: FundDisposition.keep, target: null)),
                  child: const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.savings_outlined),
                      title: Text('إبقاء في الصندوق'),
                      subtitle: Text('يمكنك ترحيله أو تصفيره لاحقاً'))),
            for (final other in owned)
              if (other.id != account.id &&
                  !other.summaryClosed &&
                  !other.archived)
                SimpleDialogOption(
                    onPressed: () => Navigator.pop(dialog,
                        (action: FundDisposition.transfer, target: other)),
                    child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.swap_horiz_rounded),
                        title: Text('ترحيل إلى ${other.name}'))),
            SimpleDialogOption(
                onPressed: () => Navigator.pop(
                    dialog, (action: FundDisposition.reset, target: null)),
                child: const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.restart_alt_rounded),
                    title: Text('تصفير المتبقي'))),
            TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('إلغاء')),
          ],
        ),
      );
      if (!mounted || choice == null) return;
      destination = choice.target;
      disposition = choice.action;
    }
    final action = switch (disposition) {
      FundDisposition.keep =>
        'سيبقى رصيد الصندوق ${formatAmount(amount)} دون تغيير.',
      FundDisposition.reset =>
        'سيتم تصفير ${formatAmount(amount)} دون ترحيل. لا يمكن التراجع.',
      FundDisposition.transfer =>
        'سيتم ترحيل ${formatAmount(amount)} إلى صندوق ${destination!.name}. لا يمكن التراجع.',
    };
    final confirmed = await confirmAction(
      title: closing
          ? 'إغلاق خلاصة ${account.name}؟'
          : 'إدارة صندوق ${account.name}',
      message: [
        if (closing) 'سيتم حفظ نتيجة الخلاصة ${formatAmount(result)} نهائياً.',
        if (mobile) action
      ].join('\n'),
      confirmLabel: closing
          ? 'إغلاق واعتماد'
          : destination == null
              ? 'تأكيد التصفير'
              : 'تأكيد الترحيل',
    );
    if (!confirmed || !mounted) return;
    try {
      if (mobile) {
        await FundClosureStore(repository).apply(
            accountId: account.id,
            expectedBalance: amount,
            summary: closing ? (received: received, expenses: expenses) : null,
            disposition: disposition,
            destinationId: destination?.id);
      } else {
        await repository.closeExpenseSummary(
            accountId: account.id, finalSummary: result);
      }
      showSuccess(closing
          ? 'تم اعتماد الخلاصة وإغلاق الحساب'
          : destination == null
              ? 'تم تصفير الصندوق'
              : 'تم ترحيل المتبقي');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _exportPdf(
    FinancialAccount account,
    double receivedAdvancesTotal,
    double expenses,
    List<ExpenseListRecord> lists,
  ) async {
    try {
      final bytes = await PdfExportService.buildExpenseSummary(
        account: account,
        receivedAdvancesTotal: receivedAdvancesTotal,
        expensesTotal: expenses,
        lists: lists,
      );
      await Get.to(
        () => AppPdfPreviewPage(
          title: 'معاينة خلاصة ${account.name}',
          bytes: bytes,
          filename: 'expense-summary-${account.id}.pdf',
        ),
      );
    } catch (error) {
      showFailure(error);
    }
  }
}

class _AccountSelector extends StatelessWidget {
  const _AccountSelector({required this.account, required this.onTap});
  final FinancialAccount account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SoftCard(
        onTap: onTap,
        child: Row(
          children: [
            const IconBadge(SolarIconsOutline.wallet),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('الحساب المالي النشط • تغيير'),
                  const SizedBox(height: 4),
                  Text(account.name,
                      style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
            ),
            const Icon(SolarIconsOutline.altArrowDown),
          ],
        ),
      );
}

class _ClientBalancesSection extends StatelessWidget {
  const _ClientBalancesSection({
    required this.clients,
    required this.loading,
  });

  final List<ClientAccountSummary> clients;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final activeClients = clients
        .where((item) => item.advancesTotal != 0 || item.expensesTotal != 0)
        .toList();
    final totalRemaining = activeClients.fold<double>(
      0,
      (total, item) => total + item.remainingBalance,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: SectionTitle('المتبقي عند العملاء')),
            if (!loading && activeClients.isNotEmpty)
              Text(
                formatAmount(totalRemaining),
                style: const TextStyle(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (loading)
          const SoftCard(
            child: Center(child: Text('جارٍ حساب أرصدة العملاء...')),
          )
        else if (activeClients.isEmpty)
          const SoftCard(
            child: Text('لا توجد سلف موزعة على العملاء في هذا الحساب.'),
          )
        else
          ...activeClients.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        const IconBadge(SolarIconsOutline.userRounded,
                            color: AppColors.secondary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.client.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              item.hasAmountDue
                                  ? 'يطلب'
                                  : item.isSettled
                                      ? 'متوازن'
                                      : 'المتبقي لديه',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.outline,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              formatAmount(
                                item.hasAmountDue
                                    ? item.amountDue
                                    : item.remainingBalance,
                              ),
                              style: TextStyle(
                                color: item.remainingBalance < 0
                                    ? AppColors.danger
                                    : AppColors.secondary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: _ClientBalanceValue(
                            label: 'السلف المستلمة',
                            value: item.advancesTotal,
                          ),
                        ),
                        Expanded(
                          child: _ClientBalanceValue(
                            label: 'المصاريف',
                            value: item.expensesTotal,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ClientBalanceValue extends StatelessWidget {
  const _ClientBalanceValue({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.outline,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            formatAmount(value),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      );
}

class _SummaryHero extends StatelessWidget {
  const _SummaryHero({
    required this.account,
    required this.receivedAdvances,
    required this.expenses,
    required this.result,
  });
  final FinancialAccount account;
  final double receivedAdvances;
  final double expenses;
  final double result;

  @override
  Widget build(BuildContext context) {
    final isNegative = result < 0;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: isNegative ? const Color(0xFF671D2A) : AppColors.navy,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _line('مجموع الصرفيات الكلي للحساب', expenses),
          const Divider(color: Colors.white24, height: 28),
          _line('مجموع السلف المستلمة', receivedAdvances),
          const SizedBox(height: 20),
          const Text('الصندوق (السلف المستلمة - الصرفيات)',
              style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 5),
          Text(
            formatAmount(result),
            textDirection: isNegative ? TextDirection.ltr : null,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: isNegative ? AppColors.dangerLight : Colors.white,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }

  Widget _line(String label, double value) => Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: Colors.white70)),
          ),
          Text(formatAmount(value),
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700)),
        ],
      );
}
