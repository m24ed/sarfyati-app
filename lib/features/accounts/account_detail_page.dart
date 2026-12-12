import 'package:flutter/foundation.dart';
import 'mobile_account_tabs.dart';
import '../../core/widgets/desktop_detail_workspace.dart';
import '../../core/widgets/desktop_glass.dart';
import '../../core/widgets/list_card_content.dart';
import '../../core/widgets/financial_detail.dart';
import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/models/domain_models.dart';
import '../../core/finance/shared_fund.dart';
import '../../core/services/pdf_export_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/finance_cards.dart';
import '../../core/widgets/pdf_preview_page.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';
import '../clients/clients_page.dart';
import '../treasury/received_advance_dialog.dart';
import 'list_detail_page.dart';
import 'desktop_account_summary.dart';

part 'mobile_account_detail_header.dart';

class AccountDetailPage extends StatelessWidget {
  const AccountDetailPage({
    super.key,
    required this.account,
    this.initialTab = 0,
  });
  final FinancialAccount account;
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final profile = Get.find<SessionController>().profile.value!;
    final canManage = account.ownerUid == profile.uid;
    final mobile = !isDesktopDashboard &&
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    final pages = <Widget>[
      _ListsTab(
        account: account,
        profile: profile,
        directEntry: mobile,
        kind: ListKind.regular,
      ),
      _ListsTab(
        account: account,
        profile: profile,
        directEntry: mobile,
        kind: ListKind.private,
      ),
      ClientsContent(account: account, embedded: true),
      _AdvancesTab(account: account, profile: profile, mobile: mobile),
    ];
    if (isDesktopDashboard) {
      return DefaultTabController(
          length: 4,
          initialIndex: initialTab,
          child: DesktopDetailWorkspace(
              title: account.name,
              section: 'الحسابات والصناديق',
              labels: const [
                'القوائم',
                'المصروف الخاص',
                'العملاء',
                'السلف الموزعة'
              ],
              pages: pages,
              summary: canManage
                  ? _OwnerAccountSummary(account: account, profile: profile)
                  : null));
    }
    if (mobile) {
      Widget section(int index) => FinancialDetailScaffold(
            tone: FinancialDetailTone.account,
            appBar:
                AppBar(title: Text(index == 2 ? 'العملاء' : 'السلف الموزعة')),
            body: pages[index],
          );
      if (initialTab >= 2) return section(initialTab);
      return DefaultTabController(
          length: 2,
          initialIndex: initialTab,
          child: FinancialDetailScaffold(
            tone: FinancialDetailTone.account,
            appBar: AppBar(
                toolbarHeight: 48,
                title: Text(account.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                actions: [
                  IconButton(
                      tooltip: 'العملاء',
                      icon: const Icon(SolarIconsOutline.userId),
                      onPressed: () => Get.to(() => section(2))),
                  IconButton(
                      tooltip: 'السلف الموزعة',
                      icon: const Icon(SolarIconsOutline.banknote),
                      onPressed: () => Get.to(() => section(3))),
                ]),
            body: Column(children: [
              if (canManage)
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: _OwnerAccountSummary(
                        compact: true, account: account, profile: profile)),
              const Padding(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, 4),
                  child: MobileAccountTabs(labels: ['القوائم', 'مصروف خاص'])),
              Expanded(child: TabBarView(children: pages.take(2).toList())),
            ]),
          ));
    }
    return DefaultTabController(
      length: 4,
      initialIndex: initialTab,
      child: FinancialDetailScaffold(
        tone: FinancialDetailTone.account,
        appBar: AppBar(
          title: Text(account.name),
        ),
        body: Column(
          children: [
            if (canManage)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 5),
                child: _OwnerAccountSummary(
                  account: account,
                  profile: profile,
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, canManage ? 7 : 12, 20, 7),
              child: const AppSegmentedTabBar(
                labels: [
                  'القوائم',
                  'المصروف الخاص',
                  'العملاء',
                  'السلف الموزعة',
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  ...pages,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OwnerAccountSummary extends StatelessWidget {
  final bool compact;
  const _OwnerAccountSummary({
    this.compact = false,
    required this.account,
    required this.profile,
  });

  final FinancialAccount account;
  final AppUserProfile profile;

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<AppRepository>();
    return StreamBuilder<List<ExpenseListRecord>>(
      stream: repository.watchLists(
        account.id,
        profile,
        kind: ListKind.regular,
        isAccountOwner: true,
      ),
      builder: (context, listsSnapshot) {
        final lists = listsSnapshot.data ?? const <ExpenseListRecord>[];
        final totalExpenses =
            lists.fold<double>(0, (sum, item) => sum + item.total);
        return StreamBuilder<List<MoneyOperation>>(
          stream: repository.watchAdvances(account.id),
          builder: (context, advancesSnapshot) {
            final advances = advancesSnapshot.data ?? const <MoneyOperation>[];
            final distributedAdvances =
                advances.fold<double>(0, (sum, item) => sum + item.amount);
            return StreamBuilder<SharedFund?>(
              key: ValueKey(account.id),
              stream: Get.find<SessionController>().fundFor(account),
              builder: (context, receivedSnapshot) {
                final receivedAdvances = receivedSnapshot.data?.received ?? 0;
                if (isDesktopDashboard) {
                  return DesktopAccountSummary(
                    expenses: totalExpenses,
                    advances: distributedAdvances,
                    received: receivedAdvances,
                    lists: lists.length,
                    onPdf: () => _previewPdf(repository, lists),
                  );
                }
                if (compact) {
                  return _MobileAccountFigures(
                      total: totalExpenses,
                      distributed: distributedAdvances,
                      count: lists.length,
                      overBudget: totalExpenses > receivedAdvances,
                      onPdf: () => _previewPdf(repository, lists));
                }
                return AccountFinanceSummaryCard(
                  flat: true,
                  accountName: account.name,
                  totalExpenses: totalExpenses,
                  distributedAdvances: distributedAdvances,
                  receivedAdvances: receivedAdvances,
                  listsCount: lists.length,
                  onPreviewPdf: () => _previewPdf(
                    repository,
                    lists,
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _previewPdf(
    AppRepository repository,
    List<ExpenseListRecord> lists,
  ) async {
    try {
      final sections = await Future.wait(
        lists.map((list) async {
          final expenses = await repository.loadExpensesForList(
            accountId: account.id,
            listId: list.id,
          );
          return AccountExpensePdfSection(list: list, expenses: expenses);
        }),
      );
      final bytes = await PdfExportService.buildAccountExpenseReport(
        account: account,
        sections: sections,
        generatedAt: DateTime.now(),
      );
      await Get.to(
        () => AppPdfPreviewPage(
          title: 'تقرير ${account.name}',
          bytes: bytes,
          filename: 'account-expenses-${account.id}.pdf',
        ),
      );
    } catch (error) {
      showFailure(error);
    }
  }
}

class _ListsTab extends StatelessWidget {
  final bool directEntry;
  const _ListsTab({
    this.directEntry = false,
    required this.account,
    required this.profile,
    required this.kind,
  });
  final FinancialAccount account;
  final AppUserProfile profile;
  final ListKind kind;

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<AppRepository>();
    final private = kind == ListKind.private;
    final canManageAccount = account.ownerUid == profile.uid;
    return StreamBuilder<List<ExpenseListRecord>>(
      stream: repository.watchLists(
        account.id,
        profile,
        kind: kind,
        isAccountOwner: canManageAccount,
      ),
      builder: (context, snapshot) {
        if (isDesktopDashboard && snapshot.hasError) {
          return const Padding(
              padding: EdgeInsets.all(18),
              child: DesktopEmptyPanel(
                icon: Icons.cloud_off_outlined,
                title: 'تعذر تحميل القوائم',
                message: 'تحقق من الاتصال وصلاحيات الحساب.',
              ));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data!;
        final content = items.isEmpty
            ? EmptyState(
                icon: private
                    ? SolarIconsOutline.lock
                    : SolarIconsOutline.billList,
                title: private ? 'لا توجد مصروفات خاصة' : 'لا توجد قوائم بعد',
                message: private
                    ? 'هذه القوائم لا تدخل ضمن مجموع الحساب، ويمكن تسديدها لاحقًا.'
                    : directEntry
                        ? 'أضف مصروفاً مباشرة أو أنشئ قائمة.'
                        : 'أنشئ قائمة أسبوعية أو يومية ثم أضف مصاريفك.',
              )
            : canManageAccount
                ? ReorderableListView.builder(
                    padding: EdgeInsets.fromLTRB(
                        20, 16, 20, isDesktopDashboard ? 16 : 100),
                    buildDefaultDragHandles: false,
                    itemCount: items.length,
                    onReorderItem: (oldIndex, newIndex) async {
                      final reordered = [...items];
                      final moved = reordered.removeAt(oldIndex);
                      reordered.insert(newIndex, moved);
                      try {
                        await repository.reorderLists(
                          accountId: account.id,
                          orderedListIds:
                              reordered.map((item) => item.id).toList(),
                        );
                      } catch (error) {
                        showFailure(error);
                      }
                    },
                    itemBuilder: (context, index) => Padding(
                      key: ValueKey(items[index].id),
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _listCard(
                        context,
                        item: items[index],
                        repository: repository,
                        private: private,
                        dragHandle: ReorderableDragStartListener(
                          index: index,
                          child: const Tooltip(
                            message: 'اسحب لترتيب القوائم',
                            child: Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(SolarIconsOutline.menuDots),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: EdgeInsets.fromLTRB(
                        20, 16, 20, isDesktopDashboard ? 16 : 100),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => _listCard(
                      context,
                      item: items[index],
                      repository: repository,
                      private: private,
                    ),
                  );
        if (isDesktopDashboard) {
          void addExpense() =>
              showDirectExpenseDialog(account, kind, repository);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(private ? 'المصروف الخاص' : 'قوائم المصاريف',
                          style: Theme.of(context).textTheme.titleLarge),
                      Wrap(spacing: 8, runSpacing: 6, children: [
                        OutlinedButton.icon(
                            onPressed: () => _createList(repository),
                            icon: const Icon(Icons.create_new_folder_outlined,
                                size: 18),
                            label: const Text('قائمة جديدة')),
                        if (items.isNotEmpty)
                          FilledButton.icon(
                              onPressed: addExpense,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('إضافة مصروف')),
                      ]),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: items.isEmpty
                      ? ListView(padding: const EdgeInsets.all(18), children: [
                          DesktopEmptyPanel(
                            icon: private
                                ? Icons.lock_outline
                                : Icons.receipt_long_outlined,
                            title: private
                                ? 'لا توجد مصروفات خاصة'
                                : 'لا توجد قوائم بعد',
                            message: private
                                ? 'سجّل مصروفاً خاصاً. سيُحفظ في قائمة خاصة خارج مجموع الحساب.'
                                : 'يمكنك تسجيل أول مصروف مباشرة أو إنشاء قائمة لتنظيمه.',
                            action: FilledButton.icon(
                                onPressed: addExpense,
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('إضافة مصروف')),
                          ),
                        ])
                      : content,
                ),
              ]);
        }
        return Stack(children: [
          content,
          PositionedDirectional(
            start: 20,
            end: 20,
            bottom: 20,
            child: directEntry
                ? Row(children: [
                    Expanded(
                        child: AppBottomActionButton(
                            icon: SolarIconsOutline.addCircle,
                            label: 'إضافة مصروف',
                            onPressed: () => showDirectExpenseDialog(
                                account, kind, repository))),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                        onPressed: () => _createList(repository),
                        icon: const Icon(SolarIconsOutline.billList),
                        label: const Text('قائمة جديدة')),
                  ])
                : AppBottomActionButton(
                    onPressed: () => _createList(repository),
                    icon: SolarIconsOutline.addCircle,
                    label: private ? 'إضافة مصروف خاص' : 'إضافة قائمة جديدة',
                  ),
          ),
        ]);
      },
    );
  }

  Widget _listCard(
    BuildContext context, {
    required ExpenseListRecord item,
    required AppRepository repository,
    required bool private,
    Widget? dragHandle,
  }) =>
      SoftCard(
        radius: 32,
        onTap: () => Get.to(() => ListDetailPage(
              account: account,
              list: item,
            )),
        child: ListCardContent(
          title: item.name,
          date: private
              ? 'خارج إجمالي الحساب • ${formatDate(item.createdAt)}'
              : formatDate(item.createdAt),
          leading: IconBadge(
              private ? SolarIconsOutline.lock : SolarIconsOutline.billList,
              color: AppColors.primary),
          amount: _VisibleListTotal(
              account: account,
              list: item,
              profile: profile,
              repository: repository),
          actions: [
            if (dragHandle != null) dragHandle,
            if (account.ownerUid == profile.uid ||
                item.createdByUid == profile.uid)
              PopupMenuButton<String>(
                icon: const Icon(SolarIconsOutline.menuDots),
                onSelected: (value) async {
                  if (value == 'edit') {
                    await _editList(repository, item);
                  } else if (value == 'delete') {
                    await _deleteList(repository, item);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text('تعديل الاسم والتاريخ'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('حذف القائمة'),
                  ),
                ],
              ),
          ],
        ),
      );

  Future<void> _deleteList(
    AppRepository repository,
    ExpenseListRecord item,
  ) async {
    if (account.ownerUid != profile.uid) {
      showFailure('حذف القائمة من صلاحية منشئ الحساب المالي فقط');
      return;
    }
    final confirmed = await confirmAction(
      title: 'حذف القائمة؟',
      message:
          'سيتم حذف القائمة وكل المصاريف والقوائم الفرعية الموجودة داخلها.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await repository.deleteList(account.id, item.id);
      showSuccess('تم حذف القائمة');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _createList(AppRepository repository) async {
    final draft = await showAppBottomSheet<_ListDetailsDraft>(
      context: Get.context!,
      builder: (_) => _ListDetailsForm(
        title: kind == ListKind.private ? 'مصروف خاص جديد' : 'قائمة جديدة',
        submitLabel: 'إنشاء',
      ),
    );
    if (draft == null) return;
    try {
      await repository.createList(
        account.id,
        draft.name,
        kind,
        date: draft.date,
      );
      showSuccess('تم إنشاء القائمة');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _editList(
    AppRepository repository,
    ExpenseListRecord list,
  ) async {
    final draft = await showAppBottomSheet<_ListDetailsDraft>(
      context: Get.context!,
      builder: (_) => _ListDetailsForm(
        title: 'تعديل القائمة',
        submitLabel: 'حفظ التعديل',
        initialName: list.name,
        initialDate: list.createdAt,
      ),
    );
    if (draft == null) return;
    try {
      await repository.updateList(
        accountId: account.id,
        listId: list.id,
        name: draft.name,
        date: draft.date,
      );
      showSuccess('تم تعديل اسم القائمة وتاريخها');
    } catch (error) {
      showFailure(error);
    }
  }
}

class _VisibleListTotal extends StatelessWidget {
  const _VisibleListTotal({
    required this.account,
    required this.list,
    required this.profile,
    required this.repository,
  });

  final FinancialAccount account;
  final ExpenseListRecord list;
  final AppUserProfile profile;
  final AppRepository repository;

  @override
  Widget build(BuildContext context) => StreamBuilder<double>(
        stream: repository.watchVisibleListTotal(
          account: account,
          list: list,
          profile: profile,
        ),
        builder: (context, snapshot) => Text(
          formatAmount(snapshot.data ?? 0),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      );
}

class _ListDetailsDraft {
  const _ListDetailsDraft({required this.name, required this.date});

  final String name;
  final DateTime date;
}

class _ListDetailsForm extends StatefulWidget {
  const _ListDetailsForm({
    required this.title,
    required this.submitLabel,
    this.initialName = '',
    this.initialDate,
  });

  final String title;
  final String submitLabel;
  final String initialName;
  final DateTime? initialDate;

  @override
  State<_ListDetailsForm> createState() => _ListDetailsFormState();
}

class _ListDetailsFormState extends State<_ListDetailsForm> {
  late final TextEditingController _name;
  late final TextEditingController _date;
  late DateTime _selectedDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initialName);
    _selectedDate = widget.initialDate ?? DateTime.now();
    _date = TextEditingController(text: formatDate(_selectedDate));
  }

  @override
  void dispose() {
    _name.dispose();
    _date.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final value = await showAppDatePickerBottomSheet(
      context: context,
      initialDate: _selectedDate,
    );
    if (!mounted || value == null) return;
    setState(() {
      _selectedDate = value;
      _date.text = formatDate(value);
    });
  }

  void _submit() {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'أدخل اسم القائمة');
      return;
    }
    Navigator.of(context).pop(
      _ListDetailsDraft(name: _name.text.trim(), date: _selectedDate),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'اسم القائمة'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _date,
              readOnly: true,
              onTap: _pickDate,
              decoration: const InputDecoration(
                labelText: 'تاريخ القائمة',
                prefixIcon: Icon(SolarIconsOutline.calendar),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submit,
                child: Text(widget.submitLabel),
              ),
            ),
          ],
        ),
      );
}

class _AdvancesTab extends StatelessWidget {
  const _AdvancesTab({required this.account, required this.profile, required this.mobile});
  final bool mobile;
  final FinancialAccount account;
  final AppUserProfile profile;

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<AppRepository>();
    return StreamBuilder<List<MoneyOperation>>(
      stream: repository.watchAdvances(
        account.id,
        createdByUid: profile.uid,
      ),
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <MoneyOperation>[];
        final bottomInset = mobile ? MediaQuery.paddingOf(context).bottom : 0.0;
        const empty = EmptyState(
          icon: SolarIconsOutline.banknote,
          title: 'لا توجد سلف موزعة',
          message: 'السلف التي تُعطى للعملاء ستظهر هنا مع المصدر والتاريخ.',
        );
        return Stack(
          children: [
            if (items.isEmpty && mobile)
              ListView(
                padding: EdgeInsets.only(bottom: 100 + bottomInset),
                children: const [empty],
              )
            else if (items.isEmpty)
              empty
            else
              ListView.separated(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 100 + bottomInset),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return SoftCard(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const IconBadge(SolarIconsOutline.banknote,
                          color: AppColors.secondary),
                      title: Text(item.title),
                      subtitle:
                          Text('${item.source} • ${formatDate(item.date)}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formatAmount(item.amount),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          PopupMenuButton<String>(
                            icon: const Icon(SolarIconsOutline.menuDots),
                            onSelected: (value) => _handleAdvanceAction(
                              repository,
                              item,
                              value,
                            ),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('تعديل السلفة'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('حذف السلفة'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            PositionedDirectional(
              start: 20,
              end: isDesktopDashboard ? null : 20,
              bottom: 20 + bottomInset,
              width: isDesktopDashboard ? 210 : null,
              child: AppBottomActionButton(
                onPressed: () => _addAdvance(repository),
                icon: SolarIconsOutline.addCircle,
                label: 'تسجيل سلفة',
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addAdvance(AppRepository repository) async {
    ClientRecord? selectedClient;
    final profile = Get.find<SessionController>().profile.value!;
    final clients = await repository
        .watchClients(
          account.id,
          addedByUid: account.ownerUid == profile.uid ? null : profile.uid,
        )
        .first;
    if (clients.isEmpty) {
      showFailure('أضف عميلًا إلى الحساب أولًا');
      return;
    }
    final amount = TextEditingController();
    final source = TextEditingController();
    var selectedDate = DateTime.now();
    final date = TextEditingController(text: formatDate(selectedDate));
    final accepted = await showAppBottomSheet<bool>(
      context: Get.context!,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setState) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('تسجيل سلفة ممنوحة',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              DropdownButtonFormField<ClientRecord>(
                icon: const Icon(SolarIconsOutline.altArrowDown),
                initialValue: selectedClient,
                decoration: const InputDecoration(labelText: 'العميل'),
                items: clients
                    .map((item) => DropdownMenuItem(
                          value: item,
                          child: Text(item.name),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => selectedClient = value),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'المبلغ'),
                inputFormatters: const [ThousandsSeparatorInputFormatter()],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: source,
                decoration: const InputDecoration(labelText: 'المصدر'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: date,
                readOnly: true,
                onTap: () async {
                  final picked = await showAppDatePickerBottomSheet(
                    context: context,
                    initialDate: selectedDate,
                  );
                  if (picked == null) return;
                  setState(() {
                    selectedDate = picked;
                    date.text = formatDate(picked);
                  });
                },
                decoration: const InputDecoration(
                  labelText: 'تاريخ السلفة',
                  prefixIcon: Icon(SolarIconsOutline.calendar),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('حفظ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final value = parseAmount(amount.text);
    final sourceValue = source.text;
    amount.dispose();
    source.dispose();
    date.dispose();
    if (accepted != true ||
        selectedClient == null ||
        value == null ||
        value <= 0) {
      return;
    }
    try {
      await repository.addAdvance(
        accountId: account.id,
        clientId: selectedClient!.id,
        clientName: selectedClient!.name,
        amount: value,
        source: sourceValue,
        date: selectedDate,
      );
      showSuccess('تم تسجيل السلفة');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _handleAdvanceAction(
    AppRepository repository,
    MoneyOperation item,
    String value,
  ) async {
    if (value == 'delete') {
      final confirmed = await confirmAction(
        title: 'حذف السلفة؟',
        message:
            'سيتم حذف سلفة ${item.title} وإرجاع مبلغها إلى الصندوق الرئيسي.',
        confirmLabel: 'حذف',
        danger: true,
      );
      if (!confirmed) return;
      try {
        await repository.deleteAdvance(accountId: account.id, advance: item);
        showSuccess('تم حذف السلفة وتحديث رصيد الصندوق');
      } catch (error) {
        showFailure(error);
      }
      return;
    }
    final input = await showReceivedAdvanceInputDialog(
      Get.context!,
      initial: ReceivedAdvanceInput(
        source: item.source,
        amount: item.amount,
        date: item.date,
      ),
      title: 'تعديل السلفة الممنوحة',
      sourceLabel: 'المصدر أو الملاحظة',
      submitLabel: 'حفظ التعديل',
    );
    if (input == null) return;
    try {
      await repository.updateAdvance(
        accountId: account.id,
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
}
