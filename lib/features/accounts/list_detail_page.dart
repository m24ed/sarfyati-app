import 'direct_expense_list.dart';
import '../../core/widgets/move_expense_sheet.dart';
import '../../core/widgets/list_card_content.dart';
import '../../core/widgets/financial_detail.dart';
import '../../core/widgets/calculator_sheet.dart';
import 'list_detail_layout.dart';
import 'dart:async';
import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import '../../core/models/list_receipt.dart';
import '../../core/widgets/list_receipts_section.dart';
import 'package:get/get.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/models/domain_models.dart';
import '../../core/services/pdf_export_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/finance_cards.dart';
import '../../core/widgets/pdf_preview_page.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';

class ListDetailPage extends StatefulWidget {
  const ListDetailPage({super.key, required this.account, required this.list});
  final FinancialAccount account;
  final ExpenseListRecord list;

  @override
  State<ListDetailPage> createState() => _ListDetailPageState();
}

class _ListDetailPageState extends State<ListDetailPage>
    with SingleTickerProviderStateMixin {
  FinancialAccount get account => widget.account;
  ExpenseListRecord get list => widget.list;
  late final TabController _tabs =
      TabController(length: usesMobileListLayout ? 3 : 4, vsync: this);
  final _receipts = GlobalKey<ListReceiptsSectionState>();
  bool _receiptBusy = false;
  bool _openingCapture = false;
  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _captureReceipt(bool scan) async {
    if (_receiptBusy || _openingCapture) return;
    _openingCapture = true;
    try {
      _tabs.index = 2;
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await _receipts.currentState?.capture(scan);
    } finally {
      _openingCapture = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = Get.find<SessionController>().profile.value!;
    final repository = Get.find<AppRepository>();
    final canManage =
        account.ownerUid == profile.uid || list.createdByUid == profile.uid;
    final canAdd = canManage || list.isSharedWith(profile);
    final participants = canManage
        ? _ListParticipants(
            account: account,
            list: list,
            profile: profile,
            repository: repository)
        : const EmptyState(
            icon: SolarIconsOutline.usersGroupRounded,
            title: 'العملاء المضافون للقائمة',
            message: 'إدارة العملاء متاحة لمالك الحساب أو منشئ القائمة.');
    return ListDetailLayout(
      participants: usesMobileListLayout ? participants : null,
      title: list.name,
      controller: _tabs,
      tabLabels: usesMobileListLayout
          ? const ['مصاريف مباشرة', 'قوائم فرعية', 'فواتير']
          : const [
              'المصاريف المباشرة',
              'القوائم الفرعية',
              'الفواتير',
              'العملاء المضافون للقائمة',
            ],
      summary: _LiveListSummary(
          account: account,
          list: list,
          profile: profile,
          repository: repository,
          onPreviewPdf: () => _previewList(repository, profile)),
      busy: _receiptBusy,
      onAddExpense: canAdd ? () => _addExpense(repository, profile) : null,
      onAddImage: canAdd ? () => _captureReceipt(false) : null,
      onScan: canAdd && Theme.of(context).platform == TargetPlatform.android
          ? () => _captureReceipt(true)
          : null,
      pages: [
        ExpenseSection(
            account: account,
            list: list,
            profile: profile,
            repository: repository),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle('القوائم الفرعية',
              action: canAdd ? 'إضافة' : null,
              onAction: canAdd ? () => _addSublist(repository) : null),
          const SizedBox(height: 10),
          _Sublists(
              account: account,
              list: list,
              profile: profile,
              repository: repository),
        ]),
        ListReceiptsSection(
            key: _receipts,
            scope: ReceiptScope.account(accountId: account.id, listId: list.id),
            isAccountOwner: account.ownerUid == profile.uid,
            showActions: false,
            onBusyChanged: (busy) {
              if (mounted) setState(() => _receiptBusy = busy);
            }),
        if (!usesMobileListLayout) participants,
      ],
    );
  }

  Future<void> _addSublist(AppRepository repository) async {
    final draft = await showAppBottomSheet<_SublistDetailsDraft>(
      context: Get.context!,
      builder: (_) => const _SublistDetailsForm(
        title: 'قائمة فرعية جديدة',
        submitLabel: 'إنشاء',
      ),
    );
    if (draft == null) return;
    try {
      await repository.createSublist(
        account.id,
        list.id,
        draft.name,
        date: draft.date,
      );
      showSuccess('تم إنشاء القائمة الفرعية');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _addExpense(
      AppRepository repository, AppUserProfile profile) async {
    await showExpenseDialog(
      account: account,
      list: list,
      repository: repository,
    );
  }

  Future<void> _previewList(
    AppRepository repository,
    AppUserProfile profile,
  ) async {
    try {
      final createdByUid =
          canViewAllListEntries(account, list, profile) ? null : profile.uid;
      final sublists = await repository.loadSublistsForList(
          accountId: account.id,
          listId: list.id,
          createdByUid: createdByUid,
          participantEmail: profile.email);
      final sublistExpenses = await Future.wait(
        sublists.map(
          (sublist) => repository.loadExpensesForList(
            accountId: account.id,
            listId: list.id,
            sublistId: sublist.id,
            createdByUid: createdByUid,
          ),
        ),
      );
      final sublistReceipts = await Future.wait(
        sublists.map((sublist) => _loadAccountPdfReceipts(
              repository,
              ReceiptScope.accountSublist(
                accountId: account.id,
                listId: list.id,
                sublistId: sublist.id,
              ),
              isAccountOwner: account.ownerUid == profile.uid,
            )),
      );
      final listReceipts = await _loadAccountPdfReceipts(
        repository,
        ReceiptScope.account(accountId: account.id, listId: list.id),
        isAccountOwner: account.ownerUid == profile.uid,
      );
      final directExpenses = await repository.loadExpensesForList(
        accountId: account.id,
        listId: list.id,
        sublistId: '',
        createdByUid: createdByUid,
      );
      final sections = <ExpenseListPdfSection>[
        for (var index = 0; index < sublists.length; index++)
          ExpenseListPdfSection(
            title: sublists[index].name,
            expenses: sublistExpenses[index],
            receipts: sublistReceipts[index],
          ),
        if (directExpenses.isNotEmpty)
          ExpenseListPdfSection(
            title: 'المصاريف المباشرة',
            expenses: directExpenses,
          ),
      ];
      final expenses = sections
          .expand((section) => section.expenses)
          .toList(growable: false);
      final bytes = await PdfExportService.buildExpenseList(
        account: account,
        list: list,
        expenses: expenses,
        generatedAt: DateTime.now(),
        sections: sections,
        receipts: listReceipts,
      );
      await Get.to(
        () => AppPdfPreviewPage(
          title: 'معاينة ${list.name}',
          bytes: bytes,
          filename: 'expense-list-${list.id}.pdf',
        ),
      );
    } catch (error) {
      showFailure(error);
    }
  }
}

class _LiveListSummary extends StatelessWidget {
  const _LiveListSummary({
    required this.account,
    required this.list,
    required this.profile,
    required this.repository,
    required this.onPreviewPdf,
  });

  final FinancialAccount account;
  final ExpenseListRecord list;
  final AppUserProfile profile;
  final AppRepository repository;
  final VoidCallback onPreviewPdf;

  @override
  Widget build(BuildContext context) {
    if (canViewAllListEntries(account, list, profile)) {
      return StreamBuilder<List<ExpenseListRecord>>(
        stream: repository.watchLists(
          account.id,
          profile,
          kind: list.kind,
          isAccountOwner: account.ownerUid == profile.uid,
        ),
        builder: (context, snapshot) {
          final current = (snapshot.data ?? const <ExpenseListRecord>[])
              .where((item) => item.id == list.id)
              .firstOrNull;
          return _ListDetailSummary(
            flat: true,
            listName: current?.name ?? list.name,
            total: current?.total ?? list.total,
            privateList: list.kind == ListKind.private,
            onPreviewPdf: onPreviewPdf,
          );
        },
      );
    }
    return StreamBuilder<double>(
      stream: repository.watchVisibleListTotal(
        account: account,
        list: list,
        profile: profile,
      ),
      builder: (context, snapshot) => _ListDetailSummary(
        flat: true,
        listName: list.name,
        total: snapshot.data ?? 0,
        privateList: list.kind == ListKind.private,
        onPreviewPdf: onPreviewPdf,
      ),
    );
  }
}

class _ListParticipants extends StatelessWidget {
  const _ListParticipants({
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
  Widget build(BuildContext context) => StreamBuilder<List<ExpenseListRecord>>(
        stream: repository.watchLists(
          account.id,
          profile,
          kind: list.kind,
          isAccountOwner: account.ownerUid == profile.uid,
        ),
        builder: (context, listSnapshot) {
          final current = (listSnapshot.data ?? const <ExpenseListRecord>[])
                  .where((item) => item.id == list.id)
                  .firstOrNull ??
              list;
          return StreamBuilder<List<ClientRecord>>(
            stream: repository.watchClients(
              account.id,
              addedByUid: account.ownerUid == profile.uid ? null : profile.uid,
            ),
            builder: (context, clientSnapshot) {
              final clients = clientSnapshot.data ?? const <ClientRecord>[];
              final participants = clients.where((client) {
                final email = client.email.trim().toLowerCase();
                return current.participantClientIds.contains(client.id) ||
                    (email.isNotEmpty &&
                        current.participantEmails.contains(email));
              }).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionTitle(
                    'العملاء المشاركون',
                    action: 'إضافة عميل',
                    onAction: () => _addParticipant(
                      context,
                      clients,
                      current,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SoftCard(
                    child: participants.isEmpty
                        ? Text(
                            'لم تتم إضافة أي عميل إلى هذه القائمة.',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                          )
                        : Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: participants
                                .map(
                                  (client) => InputChip(
                                    avatar: UserAvatar(
                                      name: client.name,
                                      photoUrl: client.photoUrl,
                                      radius: 13,
                                      borderWidth: 0,
                                    ),
                                    label: Text(client.name),
                                    deleteIcon: const Icon(
                                      SolarIconsOutline.closeCircle,
                                      size: 24,
                                    ),
                                    onDeleted: () => _removeParticipant(client),
                                  ),
                                )
                                .toList(),
                          ),
                  ),
                ],
              );
            },
          );
        },
      );

  Future<void> _addParticipant(
    BuildContext context,
    List<ClientRecord> clients,
    ExpenseListRecord current,
  ) async {
    final available = clients.where((client) {
      final email = client.email.trim().toLowerCase();
      final alreadyAdded = current.participantClientIds.contains(client.id) ||
          (email.isNotEmpty && current.participantEmails.contains(email));
      return !alreadyAdded;
    }).toList();
    final selected = await _selectOrCreateAccountClient(
      context: context,
      repository: repository,
      account: account,
      available: available,
      title: 'إضافة عميل إلى القائمة',
    );
    if (selected == null) return;
    try {
      await repository.addListParticipant(
        accountId: account.id,
        listId: list.id,
        client: selected,
      );
      showSuccess('تمت إضافة ${selected.name} إلى القائمة');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _removeParticipant(ClientRecord client) async {
    final isLocal = client.email.trim().isEmpty;
    final confirmed = await confirmAction(
      title: 'إزالة العميل من القائمة؟',
      message: isLocal
          ? 'سيتم حذف ${client.name} من المشاركين في هذه القائمة.'
          : 'لن يتمكن ${client.name} من إضافة مشتريات جديدة إلى هذه القائمة.',
      confirmLabel: 'إزالة',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await repository.removeListParticipant(
        accountId: account.id,
        listId: list.id,
        client: client,
      );
      showSuccess('تمت إزالة العميل من القائمة');
    } catch (error) {
      showFailure(error);
    }
  }
}

class _NewParticipantDraft {
  const _NewParticipantDraft({required this.name, required this.email});

  final String name;
  final String email;
}

Future<ClientRecord?> _selectOrCreateAccountClient({
  required BuildContext context,
  required AppRepository repository,
  required FinancialAccount account,
  required List<ClientRecord> available,
  required String title,
}) async {
  final createNew = Object();
  final choice = await showAppBottomSheet<Object>(
    context: context,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(sheetContext).textTheme.titleLarge),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => Navigator.of(sheetContext).pop(createNew),
              icon: const Icon(SolarIconsOutline.userPlusRounded),
              label: const Text('إنشاء عميل جديد'),
            ),
          ),
          if (available.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'أو اختر عميلاً مرتبطاً بالحساب',
              style: TextStyle(
                color: Theme.of(sheetContext).colorScheme.outline,
              ),
            ),
            const SizedBox(height: 6),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: available.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final client = available[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: UserAvatar(
                      name: client.name,
                      photoUrl: client.photoUrl,
                      radius: 20,
                    ),
                    title: Text(client.name),
                    subtitle: Text(
                      client.email.trim().isEmpty ? 'عميل محلي' : client.email,
                    ),
                    trailing: const Icon(SolarIconsOutline.addCircle),
                    onTap: () => Navigator.of(context).pop(client),
                  );
                },
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Text(
              'لا يوجد عميل متاح في هذا الحساب. أنشئ عميلاً من الزر أعلاه.',
              style: TextStyle(
                color: Theme.of(sheetContext).colorScheme.outline,
              ),
            ),
          ],
        ],
      ),
    ),
  );
  if (choice is ClientRecord) return choice;
  if (!identical(choice, createNew)) return null;
  if (!context.mounted) return null;

  final draft = await _showNewParticipantForm(context);
  if (draft == null) return null;
  try {
    final directoryId = await repository.addDirectoryClient(
      name: draft.name,
      email: draft.email,
    );
    final clientId = await repository.addClient(
      accountId: account.id,
      name: draft.name,
      email: draft.email,
      directoryClientId: directoryId,
    );
    return ClientRecord(
      id: clientId,
      name: draft.name,
      email: draft.email,
      uid: null,
      isVirtual: draft.email.isEmpty,
      directoryClientId: directoryId,
    );
  } catch (error) {
    showFailure(error);
    return null;
  }
}

Future<_NewParticipantDraft?> _showNewParticipantForm(
  BuildContext context,
) async {
  final name = TextEditingController();
  final email = TextEditingController();
  var useEmail = false;
  String? errorText;
  final result = await showAppBottomSheet<_NewParticipantDraft>(
    context: context,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setState) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'إنشاء عميل جديد',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('بالاسم')),
                ButtonSegment(value: true, label: Text('مع البريد')),
              ],
              selected: {useEmail},
              onSelectionChanged: (selection) => setState(() {
                useEmail = selection.first;
                errorText = null;
              }),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'اسم العميل'),
              onChanged: (_) {
                if (errorText != null) setState(() => errorText = null);
              },
            ),
            if (useEmail) ...[
              const SizedBox(height: 12),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'البريد الإلكتروني',
                ),
                onChanged: (_) {
                  if (errorText != null) setState(() => errorText = null);
                },
              ),
            ],
            if (errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                errorText!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  final normalizedName = name.text.trim();
                  final normalizedEmail = email.text.trim().toLowerCase();
                  if (normalizedName.isEmpty) {
                    setState(() => errorText = 'أدخل اسم العميل');
                    return;
                  }
                  if (useEmail && !GetUtils.isEmail(normalizedEmail)) {
                    setState(
                      () => errorText = 'أدخل بريداً إلكترونياً صحيحاً',
                    );
                    return;
                  }
                  Navigator.of(context).pop(
                    _NewParticipantDraft(
                      name: normalizedName,
                      email: useEmail ? normalizedEmail : '',
                    ),
                  );
                },
                icon: const Icon(SolarIconsOutline.userPlusRounded),
                label: const Text('إنشاء وإضافة'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  name.dispose();
  email.dispose();
  return result;
}

class _Sublists extends StatelessWidget {
  const _Sublists({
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
  Widget build(BuildContext context) => StreamBuilder<List<SublistRecord>>(
        stream: repository.watchSublists(
          account.id,
          list.id,
          profile,
          isAccountOwner: canViewAllListEntries(account, list, profile),
        ),
        builder: (context, snapshot) {
          final items = snapshot.data ?? const <SublistRecord>[];
          if (items.isEmpty) {
            return Text(
              'يمكنك الإضافة مباشرة أو إنشاء قائمة فرعية مثل «مصاريف يوم الأحد».',
              style: TextStyle(color: Theme.of(context).colorScheme.outline),
            );
          }
          final canReorder = account.ownerUid == profile.uid ||
              list.createdByUid == profile.uid;
          if (!canReorder) {
            return Column(
              children: [
                for (final entry in items.indexed)
                  _sublistCard(
                    context,
                    item: entry.$2,
                    index: entry.$1,
                  ),
              ],
            );
          }
          return ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: items.length,
            onReorderItem: (oldIndex, newIndex) async {
              final reordered = [...items];
              final moved = reordered.removeAt(oldIndex);
              reordered.insert(newIndex, moved);
              try {
                await repository.reorderSublists(
                  accountId: account.id,
                  listId: list.id,
                  orderedSublistIds: reordered.map((item) => item.id).toList(),
                );
              } catch (error) {
                showFailure(error);
              }
            },
            itemBuilder: (context, index) => _sublistCard(
              context,
              key: ValueKey(items[index].id),
              item: items[index],
              index: index,
              dragHandle: ReorderableDragStartListener(
                index: index,
                child: const Tooltip(
                  message: 'اسحب لتغيير الترتيب',
                  child: Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(SolarIconsOutline.menuDots),
                  ),
                ),
              ),
            ),
          );
        },
      );

  Widget _sublistCard(
    BuildContext context, {
    Key? key,
    required SublistRecord item,
    required int index,
    Widget? dragHandle,
  }) =>
      Padding(
        key: key,
        padding: const EdgeInsets.only(bottom: 10),
        child: SoftCard(
          radius: 32,
          onTap: () => Get.to(() => SublistPage(
                account: account,
                list: list,
                sublist: item,
              )),
          child: ListCardContent(
            title: item.name,
            date: formatDate(item.createdAt),
            leading: const IconBadge(SolarIconsOutline.billList),
            amount: _VisibleSublistTotal(
                account: account,
                list: list,
                sublist: item,
                profile: profile,
                repository: repository),
            actions: [
              Text((index + 1).toString(),
                  style: const TextStyle(color: AppColors.primaryLight)),
              if (account.ownerUid == profile.uid ||
                  item.createdByUid == profile.uid)
                PopupMenuButton<String>(
                  icon: const Icon(SolarIconsOutline.menuDots),
                  onSelected: (value) {
                    if (value == 'edit') {
                      _editSublist(item);
                    } else if (value == 'delete') {
                      _deleteSublist(item);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('تعديل الاسم والتاريخ'),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('حذف القائمة الفرعية'),
                    ),
                  ],
                ),
              if (dragHandle != null) dragHandle,
              const Icon(SolarIconsOutline.altArrowLeft),
            ],
          ),
        ),
      );

  Future<void> _editSublist(SublistRecord sublist) async {
    final draft = await showAppBottomSheet<_SublistDetailsDraft>(
      context: Get.context!,
      builder: (_) => _SublistDetailsForm(
        title: 'تعديل القائمة الفرعية',
        submitLabel: 'حفظ التعديل',
        initialName: sublist.name,
        initialDate: sublist.createdAt,
      ),
    );
    if (draft == null) return;
    try {
      await repository.updateSublist(
        accountId: account.id,
        listId: list.id,
        sublistId: sublist.id,
        name: draft.name,
        date: draft.date,
      );
      showSuccess('تم تعديل القائمة الفرعية');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _deleteSublist(SublistRecord sublist) async {
    if (account.ownerUid != profile.uid) {
      showFailure('حذف القائمة من صلاحية منشئ الحساب المالي فقط');
      return;
    }
    final confirmed = await confirmAction(
      title: 'حذف القائمة الفرعية؟',
      message:
          'سيتم حذف «${sublist.name}» وجميع مصاريفها، مع تحديث إجمالي القائمة والحساب وإرجاع المبالغ غير المسددة إلى الصندوق.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await repository.deleteSublist(
        account: account,
        list: list,
        sublist: sublist,
      );
      showSuccess('تم حذف القائمة الفرعية وتحديث الإجماليات');
    } catch (error) {
      showFailure(error);
    }
  }
}

class _VisibleSublistTotal extends StatelessWidget {
  const _VisibleSublistTotal({
    required this.account,
    required this.list,
    required this.sublist,
    required this.profile,
    required this.repository,
  });

  final FinancialAccount account;
  final ExpenseListRecord list;
  final SublistRecord sublist;
  final AppUserProfile profile;
  final AppRepository repository;

  @override
  Widget build(BuildContext context) {
    if (account.ownerUid == profile.uid) {
      return Text(
        formatAmount(sublist.total),
        style: const TextStyle(fontWeight: FontWeight.w700),
      );
    }
    return StreamBuilder<List<ExpenseRecord>>(
      stream: repository.watchExpenses(
        accountId: account.id,
        listId: list.id,
        sublistId: sublist.id,
        profile: profile,
      ),
      builder: (context, snapshot) => Text(
        formatAmount(
          (snapshot.data ?? const <ExpenseRecord>[])
              .fold<double>(0, (sum, expense) => sum + expense.total),
        ),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class SublistPage extends StatefulWidget {
  const SublistPage({
    super.key,
    required this.account,
    required this.list,
    required this.sublist,
  });
  final FinancialAccount account;
  final ExpenseListRecord list;
  final SublistRecord sublist;

  @override
  State<SublistPage> createState() => _SublistPageState();
}

class _SublistPageState extends State<SublistPage>
    with SingleTickerProviderStateMixin {
  FinancialAccount get account => widget.account;
  ExpenseListRecord get list => widget.list;
  SublistRecord get sublist => widget.sublist;
  late final TabController _tabs =
      TabController(length: usesMobileListLayout ? 2 : 3, vsync: this);
  final _receipts = GlobalKey<ListReceiptsSectionState>();
  bool _receiptBusy = false;
  bool _openingCapture = false;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _captureReceipt(bool scan) async {
    if (_receiptBusy || _openingCapture) return;
    _openingCapture = true;
    try {
      _tabs.index = 1;
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await _receipts.currentState?.capture(scan);
    } finally {
      _openingCapture = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<AppRepository>();
    final profile = Get.find<SessionController>().profile.value!;
    final canManage =
        account.ownerUid == profile.uid || sublist.createdByUid == profile.uid;
    final participants = canManage
        ? _SublistParticipants(
            account: account,
            list: list,
            sublist: sublist,
            profile: profile,
            repository: repository,
          )
        : const EmptyState(
            icon: SolarIconsOutline.usersGroupRounded,
            title: 'العملاء المضافون للقائمة',
            message: 'إدارة العملاء متاحة لمالك الحساب أو منشئ القائمة.',
          );
    return ListDetailLayout(
      participants: usesMobileListLayout ? participants : null,
      tone: FinancialDetailTone.sublist,
      title: sublist.name,
      controller: _tabs,
      tabLabels: usesMobileListLayout
          ? const ['مصاريف مباشرة', 'فواتير']
          : const [
              'المصاريف المباشرة',
              'الفواتير',
              'العملاء المضافون للقائمة',
            ],
      summary: _LiveSublistSummary(
        account: account,
        list: list,
        sublist: sublist,
        profile: profile,
        repository: repository,
        onPreviewPdf: () => _previewSublist(repository, profile),
      ),
      busy: _receiptBusy,
      onAddExpense: canManage ||
              sublist.participantEmails
                  .contains(profile.email.trim().toLowerCase())
          ? () => showExpenseDialog(
                account: account,
                list: list,
                sublist: sublist,
                repository: repository,
              )
          : null,
      onAddImage: canManage ? () => _captureReceipt(false) : null,
      onScan: canManage && Theme.of(context).platform == TargetPlatform.android
          ? () => _captureReceipt(true)
          : null,
      pages: [
        ExpenseSection(
          account: account,
          list: list,
          sublist: sublist,
          profile: profile,
          repository: repository,
        ),
        ListReceiptsSection(
          key: _receipts,
          scope: ReceiptScope.accountSublist(
            accountId: account.id,
            listId: list.id,
            sublistId: sublist.id,
          ),
          isAccountOwner: account.ownerUid == profile.uid,
          showActions: false,
          onBusyChanged: (busy) {
            if (mounted) setState(() => _receiptBusy = busy);
          },
        ),
        if (!usesMobileListLayout) participants,
      ],
    );
  }

  Future<void> _previewSublist(
    AppRepository repository,
    AppUserProfile profile,
  ) async {
    try {
      final expenses = await repository.loadExpensesForList(
        accountId: account.id,
        listId: list.id,
        sublistId: sublist.id,
        createdByUid: account.ownerUid == profile.uid ? null : profile.uid,
      );
      final receipts = await _loadAccountPdfReceipts(
        repository,
        ReceiptScope.accountSublist(
          accountId: account.id,
          listId: list.id,
          sublistId: sublist.id,
        ),
        isAccountOwner: account.ownerUid == profile.uid,
      );
      final pdfList = ExpenseListRecord(
        id: sublist.id,
        name: sublist.name,
        kind: list.kind,
        createdByUid: sublist.createdByUid,
        total: expenses.fold<double>(0, (sum, item) => sum + item.total),
        createdAt: sublist.createdAt,
      );
      final bytes = await PdfExportService.buildExpenseList(
        account: account,
        list: pdfList,
        expenses: expenses,
        generatedAt: DateTime.now(),
        receipts: receipts,
      );
      await Get.to(
        () => AppPdfPreviewPage(
          title: 'معاينة ${sublist.name}',
          bytes: bytes,
          filename: 'expense-sublist-${sublist.id}.pdf',
        ),
      );
    } catch (error) {
      showFailure(error);
    }
  }
}

class _SublistParticipants extends StatelessWidget {
  const _SublistParticipants({
    required this.account,
    required this.list,
    required this.sublist,
    required this.profile,
    required this.repository,
  });

  final FinancialAccount account;
  final ExpenseListRecord list;
  final SublistRecord sublist;
  final AppUserProfile profile;
  final AppRepository repository;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SublistRecord>>(
        stream: repository.watchSublists(
          account.id,
          list.id,
          profile,
          isAccountOwner: canViewAllListEntries(account, list, profile),
        ),
        builder: (context, sublistsSnapshot) {
          final current = (sublistsSnapshot.data ?? const <SublistRecord>[])
                  .where((item) => item.id == sublist.id)
                  .firstOrNull ??
              sublist;
          return StreamBuilder<List<ClientRecord>>(
            stream: repository.watchClients(
              account.id,
              addedByUid: account.ownerUid == profile.uid ? null : profile.uid,
            ),
            builder: (context, clientsSnapshot) {
              final clients = clientsSnapshot.data ?? const <ClientRecord>[];
              final attributedClients = clients
                  .where((client) => sublistIncludesClient(current, client))
                  .toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionTitle(
                    'عملاء القائمة الفرعية',
                    action: 'إضافة عميل',
                    onAction: () => _addParticipant(
                      context,
                      clients,
                      current,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SoftCard(
                    child: attributedClients.isEmpty
                        ? Text(
                            'أضف العميل الافتراضي الذي ستُحتسب عليه مصاريف هذه القائمة.',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                          )
                        : Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: attributedClients.map((client) {
                              final isCreator =
                                  client.uid?.isNotEmpty == true &&
                                      client.uid == current.createdByUid;
                              final isExplicit = current.participantClientIds
                                      .contains(client.id) ||
                                  (client.email.trim().isNotEmpty &&
                                      current.participantEmails.contains(
                                        client.email.trim().toLowerCase(),
                                      ));
                              return InputChip(
                                avatar: UserAvatar(
                                  name: client.name,
                                  photoUrl: client.photoUrl,
                                  radius: 13,
                                  borderWidth: 0,
                                ),
                                label: Text(
                                  isCreator
                                      ? '${client.name} (منشئ القائمة)'
                                      : client.name,
                                ),
                                deleteIcon: isExplicit
                                    ? const Icon(
                                        SolarIconsOutline.closeCircle,
                                        size: 24,
                                      )
                                    : null,
                                onDeleted: isExplicit
                                    ? () => _removeParticipant(client)
                                    : null,
                              );
                            }).toList(),
                          ),
                  ),
                ],
              );
            },
          );
        },
      );

  Future<void> _addParticipant(
    BuildContext context,
    List<ClientRecord> clients,
    SublistRecord current,
  ) async {
    final available = clients
        .where((client) => !sublistIncludesClient(current, client))
        .toList();
    final selected = await _selectOrCreateAccountClient(
      context: context,
      repository: repository,
      account: account,
      available: available,
      title: 'إضافة عميل إلى القائمة الفرعية',
    );
    if (selected == null) return;
    try {
      await repository.addSublistParticipant(
        accountId: account.id,
        listId: list.id,
        sublistId: sublist.id,
        client: selected,
      );
      showSuccess(
        'ستُحتسب مصاريف القائمة الفرعية على ${selected.name}',
      );
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _removeParticipant(ClientRecord client) async {
    final confirmed = await confirmAction(
      title: 'إزالة العميل من القائمة الفرعية؟',
      message: 'بعد الإزالة لن تُحتسب مصاريف هذه القائمة على ${client.name}.',
      confirmLabel: 'إزالة',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await repository.removeSublistParticipant(
        accountId: account.id,
        listId: list.id,
        sublistId: sublist.id,
        client: client,
      );
      showSuccess('تمت إزالة العميل من القائمة الفرعية');
    } catch (error) {
      showFailure(error);
    }
  }
}

class _LiveSublistSummary extends StatelessWidget {
  const _LiveSublistSummary({
    required this.account,
    required this.list,
    required this.sublist,
    required this.profile,
    required this.repository,
    required this.onPreviewPdf,
  });

  final FinancialAccount account;
  final ExpenseListRecord list;
  final SublistRecord sublist;
  final AppUserProfile profile;
  final AppRepository repository;
  final VoidCallback onPreviewPdf;

  @override
  Widget build(BuildContext context) {
    if (account.ownerUid == profile.uid) {
      return StreamBuilder<List<SublistRecord>>(
        stream: repository.watchSublists(
          account.id,
          list.id,
          profile,
          isAccountOwner: true,
        ),
        builder: (context, snapshot) {
          final current = (snapshot.data ?? const <SublistRecord>[])
              .where((item) => item.id == sublist.id)
              .firstOrNull;
          return _ListDetailSummary(
            flat: true,
            listName: sublist.name,
            total: current?.total ?? sublist.total,
            privateList: list.kind == ListKind.private,
            onPreviewPdf: onPreviewPdf,
          );
        },
      );
    }
    return StreamBuilder<List<ExpenseRecord>>(
      stream: repository.watchExpenses(
        accountId: account.id,
        listId: list.id,
        sublistId: sublist.id,
        profile: profile,
      ),
      builder: (context, snapshot) => _ListDetailSummary(
        flat: true,
        listName: sublist.name,
        total: (snapshot.data ?? const <ExpenseRecord>[])
            .fold<double>(0, (sum, expense) => sum + expense.total),
        privateList: list.kind == ListKind.private,
        onPreviewPdf: onPreviewPdf,
      ),
    );
  }
}

class ExpenseSection extends StatelessWidget {
  const ExpenseSection({
    super.key,
    required this.account,
    required this.list,
    this.sublist,
    required this.profile,
    required this.repository,
  });
  final FinancialAccount account;
  final ExpenseListRecord list;
  final SublistRecord? sublist;
  String? get sublistId => sublist?.id;
  final AppUserProfile profile;
  final AppRepository repository;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<ExpenseRecord>>(
        stream: repository.watchExpenses(
          accountId: account.id,
          listId: list.id,
          sublistId: sublistId,
          profile: profile,
          isAccountOwner: account.ownerUid == profile.uid,
        ),
        builder: (context, snapshot) {
          final items = snapshot.data ?? const <ExpenseRecord>[];
          if (items.isEmpty) {
            return const EmptyState(
              icon: SolarIconsOutline.bag,
              title: 'لا توجد عناصر',
              message: 'أضف أول عنصر مع السعر والكمية والتاريخ.',
            );
          }
          return Column(
            children: items.map((expense) {
              final canSettle = list.kind == ListKind.private &&
                  expense.createdByUid == profile.uid &&
                  !expense.settled;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  radius: 32,
                  child: Column(
                    children: [
                      ListCardContent(
                        title: expense.itemName,
                        leading: IconBadge(
                            expense.settled
                                ? SolarIconsOutline.checkCircle
                                : SolarIconsOutline.bag,
                            color: expense.settled
                                ? AppColors.secondary
                                : AppColors.primary),
                        date: formatDate(expense.date),
                        unitDetails:
                            '${formatEditableAmount(expense.quantity)} × ${formatAmount(expense.unitPrice)}',
                        amount: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(formatAmount(expense.total),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 18)),
                              const SizedBox(height: 3),
                              Text(
                                expense.fundingLabel,
                                style: TextStyle(
                                  color: expense.partySide == 'له'
                                      ? AppColors.secondary
                                      : AppColors.danger,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (list.kind == ListKind.private &&
                                  expense.settled) ...[
                                const SizedBox(height: 4),
                                const Text(
                                  'تم التسديد',
                                  style: TextStyle(
                                    color: AppColors.secondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ]),
                        actions: [
                          if (account.ownerUid == profile.uid ||
                              expense.createdByUid == profile.uid)
                            PopupMenuButton<String>(
                              icon: const Icon(SolarIconsOutline.menuDots),
                              onSelected: (value) {
                                if (value == 'edit') {
                                  _edit(expense);
                                } else if (value == 'move') {
                                  showMoveExpenseSheet(
                                      context: context,
                                      repository: repository,
                                      expense: expense,
                                      source: list,
                                      accountId: account.id,
                                      destinations: repository.watchLists(
                                          account.id, profile,
                                          kind: list.kind,
                                          isAccountOwner:
                                              account.ownerUid == profile.uid));
                                } else if (value == 'delete') {
                                  _delete(expense);
                                }
                              },
                              itemBuilder: (_) => [
                                if (expense.createdByUid == profile.uid ||
                                    list.kind == ListKind.regular)
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('تعديل العملية'),
                                  ),
                                const PopupMenuItem(
                                    value: 'move',
                                    child: Text('نقل إلى قائمة أخرى')),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('حذف العملية'),
                                ),
                              ],
                            ),
                        ],
                      ),
                      if (canSettle) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.tonalIcon(
                            onPressed: () => repository
                                .settlePrivateExpense(account.id, expense)
                                .then((_) => showSuccess(
                                    'تم تسجيل التسديد وإرجاع المبلغ للصندوق'))
                                .catchError(showFailure),
                            icon: const Icon(SolarIconsOutline.checkCircle),
                            label: const Text('تم التسديد'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      );

  Future<void> _edit(ExpenseRecord expense) async {
    await showExpenseDialog(
      account: account,
      list: list,
      sublist: sublist,
      repository: repository,
      expense: expense,
    );
  }

  Future<void> _delete(ExpenseRecord expense) async {
    final confirmed = await confirmAction(
      title: 'حذف المصروف؟',
      message:
          'سيتم حذف «${expense.itemName}» وتحديث جميع المجاميع المرتبطة به.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await repository.deleteExpense(
        accountId: account.id,
        list: list,
        expense: expense,
        sublistId: sublistId,
      );
      showSuccess('تم حذف المصروف');
    } catch (error) {
      showFailure(error);
    }
  }
}

Future<void> showDirectExpenseDialog(
    FinancialAccount account, ListKind kind, AppRepository repository) async {
  final destination = DirectExpenseList(repository.uid, kind);
  try {
    await _showExpenseDialog(
        account: account,
        list: destination.draft,
        repository: repository,
        direct: destination);
  } catch (error) {
    showFailure(error);
  }
}

Future<void> showExpenseDialog({
  required FinancialAccount account,
  required ExpenseListRecord list,
  SublistRecord? sublist,
  required AppRepository repository,
  ExpenseRecord? expense,
}) async {
  try {
    await _showExpenseDialog(
        account: account,
        list: list,
        sublist: sublist,
        repository: repository,
        expense: expense);
  } catch (error) {
    showFailure(error);
  }
}

Future<void> _showExpenseDialog({
  required FinancialAccount account,
  required ExpenseListRecord list,
  SublistRecord? sublist,
  required AppRepository repository,
  DirectExpenseList? direct,
  ExpenseRecord? expense,
}) async {
  final actorUid = Get.find<SessionController>().profile.value!.uid;
  final canChooseClientTreasury = account.ownerUid == actorUid;
  // Start both reads now, then open the form immediately. Its text fields stay
  // responsive while cached funding options are restored in the background.
  final treasuries = repository.watchTreasuries(
    account.id,
    ownerUid: canChooseClientTreasury ? null : actorUid,
  );
  final clients = canChooseClientTreasury
      ? repository.watchClients(account.id)
      : repository.loadClientForUser(account.id, actorUid).asStream();
  final currentList = repository.loadListsForClientFunding(account.id, list.id);
  final draft = await showAppBottomSheet<_ExpenseDraft>(
    context: Get.context!,
    builder: (_) => _ExpenseFormSheet(
      treasuries: treasuries,
      clients: clients,
      list: list,
      currentList: currentList,
      sublist: sublist,
      defaultOwnerUid: actorUid,
      allowDirect: canChooseClientTreasury,
      initialExpense: expense,
    ),
  );
  if (draft == null) return;
  // The repository checks the current balance inside the atomic transaction.
  // A form snapshot can precede a wallet transfer or another expense.
  try {
    if (expense == null) {
      if (direct != null) {
        await direct.ensure(repository.accounts.doc(account.id));
      }
      await repository.addExpense(
        accountId: account.id,
        list: list,
        sublistId: sublist?.id,
        itemName: draft.itemName,
        unitPrice: draft.unitPrice,
        quantity: draft.quantity,
        date: draft.date,
        treasuryId: draft.treasury?.id,
        usePersonalTreasury: !canChooseClientTreasury || draft.clientId.isEmpty,
        clientId: draft.clientId,
        partySide: draft.partySide,
      );
      showSuccess('تمت إضافة المصروف');
    } else {
      await repository.updateExpense(
        accountId: account.id,
        list: list,
        expense: expense,
        sublistId: sublist?.id,
        itemName: draft.itemName,
        unitPrice: draft.unitPrice,
        quantity: draft.quantity,
        date: draft.date,
        treasuryId:
            draft.treasury?.id ?? (draft.clientId.isNotEmpty ? '' : null),
        clientId: draft.clientId,
        partySide: draft.partySide,
      );
      showSuccess('تم تعديل عملية الشراء وتحديث المجاميع');
    }
  } catch (error) {
    showFailure(error);
  }
}

class _ExpenseDraft {
  const _ExpenseDraft({
    required this.itemName,
    required this.unitPrice,
    required this.quantity,
    required this.date,
    required this.partySide,
    this.treasury,
    this.clientId = '',
  });
  final String itemName;
  final double unitPrice;
  final double quantity;
  final DateTime date;
  final String partySide;
  final TreasuryRecord? treasury;
  final String clientId;
  double get total => unitPrice * quantity;
}

class _ExpenseFormSheet extends StatefulWidget {
  const _ExpenseFormSheet({
    required this.treasuries,
    required this.clients,
    required this.list,
    required this.currentList,
    required this.defaultOwnerUid,
    this.sublist,
    this.allowDirect = true,
    this.initialExpense,
  });
  final Stream<List<TreasuryRecord>> treasuries;
  final Stream<List<ClientRecord>> clients;
  final ExpenseListRecord list;
  final Future<ExpenseListRecord?> currentList;
  final SublistRecord? sublist;
  final String defaultOwnerUid;
  final bool allowDirect;
  final ExpenseRecord? initialExpense;

  @override
  State<_ExpenseFormSheet> createState() => _ExpenseFormSheetState();
}

class _ExpenseFormSheetState extends State<_ExpenseFormSheet> {
  late final TextEditingController _item;
  late final TextEditingController _price;
  late final TextEditingController _quantity;
  late final TextEditingController _total;
  late final TextEditingController _date;
  late final StreamSubscription<List<TreasuryRecord>> _treasurySubscription;
  late final StreamSubscription<List<ClientRecord>> _clientSubscription;
  late DateTime _selectedDate;
  List<TreasuryRecord> _treasuries = const [];
  List<ClientRecord> _allClients = const [];
  List<ClientRecord> _clients = const [];
  late ExpenseListRecord _currentList;
  Map<String, String> _treasuryOwners = const {};
  bool _loadingTreasuries = true;
  bool _loadingClients = true;
  bool _loadingList = true;
  String? _fundingLoadError;
  TreasuryRecord? _treasury;
  String _partySide = 'عليه';
  String? _error;
  String? _clientId;

  bool get _mobileAdd =>
      widget.initialExpense == null && Get.find<SessionController>().mobileFund;

  String _fundLabel(TreasuryRecord fund) =>
      '${fund.name} — ${_treasuryOwners[fund.ownerUid] ?? 'صندوق مشارك'} (${formatAmount(fund.balance)})';

  Widget _fundingDropdown() {
    final selected = (_clientId ?? '').isNotEmpty
        ? 'client:$_clientId'
        : _treasury == null || !widget.allowDirect
            ? null
            : 'fund:${_treasury!.id}';
    return DropdownButtonFormField<String>(
      key: ValueKey(('funding', selected)),
      initialValue: selected,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'الاستقطاع من'),
      items: [
        if (widget.allowDirect)
          for (final fund in _treasuries)
            DropdownMenuItem(
                value: 'fund:${fund.id}',
                child: Text(_fundLabel(fund), overflow: TextOverflow.ellipsis)),
        for (final client in _clients)
          DropdownMenuItem(
              value: 'client:${client.id}',
              child: Text('سلفة العميل • ${client.name}',
                  overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          if (value.startsWith('client:')) {
            _chooseClient(value.substring('client:'.length));
          } else {
            _chooseClient('');
            _treasury =
                _treasuries.firstWhere((fund) => 'fund:${fund.id}' == value);
          }
        });
      },
    );
  }

  void _chooseClient(String? id) {
    _clientId = id;
    final client = _clients.where((client) => client.id == id).firstOrNull;
    _treasury = client == null
        ? _treasuries
            .where((fund) => fund.ownerUid == widget.defaultOwnerUid)
            .firstOrNull
        : _treasuries
            .where((fund) =>
                client.uid != null &&
                client.uid!.isNotEmpty &&
                fund.ownerUid == client.uid)
            .firstOrNull;
    _error = null;
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialExpense;
    _item = TextEditingController(text: initial?.itemName ?? '');
    _price = TextEditingController(
      text: initial == null ? '' : formatEditableAmount(initial.unitPrice),
    );
    _quantity = TextEditingController(
      text: initial == null ? '1' : formatEditableAmount(initial.quantity),
    );
    _total = TextEditingController(
      text: initial == null ? '0' : formatEditableAmount(initial.total),
    );
    _selectedDate = initial?.date ?? DateTime.now();
    _date = TextEditingController(text: formatDate(_selectedDate));
    _partySide = initial?.partySide ?? 'عليه';
    _clientId = initial?.clientId ?? (widget.allowDirect ? '' : null);
    _currentList = widget.list;
    _loadFundingOptions();
  }

  void _loadFundingOptions() {
    _treasurySubscription = widget.treasuries.listen((items) {
      if (!mounted) return;
      setState(() {
        final selectedId = _treasury?.id ?? widget.initialExpense?.treasuryId;
        _treasuries = items;
        _treasury = items.where((item) => item.id == selectedId).firstOrNull;
        _loadingTreasuries = false;
        _syncFundingSelection();
      });
    }, onError: (Object error) {
      if (!mounted) return;
      setState(() {
        _loadingTreasuries = false;
        _fundingLoadError =
            'تعذر تحميل الصناديق. تحقق من الاتصال وأعد المحاولة.';
      });
    });
    _clientSubscription = widget.clients.listen((items) {
      if (!mounted) return;
      setState(() {
        _allClients = items;
        _treasuryOwners = {
          for (final client in items)
            if (client.uid != null && client.uid!.isNotEmpty)
              client.uid!: client.name,
          widget.defaultOwnerUid: 'صندوقك',
        };
        _loadingClients = false;
        _rebuildAssignedClients();
        _syncFundingSelection();
      });
    }, onError: (Object error) {
      if (!mounted) return;
      setState(() {
        _loadingClients = false;
        if (!widget.allowDirect) {
          _fundingLoadError =
              'تعذر تحميل بيانات العميل. تحقق من الاتصال وأعد المحاولة.';
        }
      });
    });
    widget.currentList.then((value) {
      if (!mounted) return;
      setState(() {
        _currentList = value ?? widget.list;
        _loadingList = false;
        _rebuildAssignedClients();
        _syncFundingSelection();
      });
    }).catchError((Object error) {
      if (!mounted) return;
      setState(() {
        _loadingList = false;
        _rebuildAssignedClients();
        _syncFundingSelection();
      });
    });
  }

  void _rebuildAssignedClients() {
    final assigned = _allClients.where((client) {
      final sublist = widget.sublist;
      return sublist != null &&
              (sublist.participantClientIds.isNotEmpty ||
                  sublist.participantEmails.isNotEmpty)
          ? sublistIncludesClient(sublist, client)
          : expenseListIncludesClient(_currentList, client);
    }).toList();
    final existing = _allClients
        .where((client) => client.id == widget.initialExpense?.clientId)
        .firstOrNull;
    if (existing != null &&
        !assigned.any((client) => client.id == existing.id)) {
      assigned.add(existing);
    }
    _clients = assigned;
  }

  void _syncFundingSelection() {
    final initial = widget.initialExpense;
    if (initial?.treasuryId != null && _treasury == null) {
      _treasury = _treasuries
          .where((item) => item.id == initial!.treasuryId)
          .firstOrNull;
    }
    if (initial == null && widget.allowDirect && (_clientId ?? '').isEmpty) {
      _treasury = _treasuries
          .where((item) => item.ownerUid == widget.defaultOwnerUid)
          .firstOrNull;
    }
    if (!widget.allowDirect && _clients.isNotEmpty) {
      if ((_clientId ?? '').isEmpty) {
        _clientId = _clients.length == 1 ? _clients.single.id : null;
      }
      if (_clientId != null) _chooseClient(_clientId);
    }
  }

  @override
  void dispose() {
    _treasurySubscription.cancel();
    _clientSubscription.cancel();
    _item.dispose();
    _price.dispose();
    _quantity.dispose();
    _total.dispose();
    _date.dispose();
    super.dispose();
  }

  void _calculate() {
    final price = parseAmount(_price.text) ?? 0;
    final quantity = parseAmount(_quantity.text) ?? 0;
    _total.text = formatEditableAmount(price * quantity);
    if (_error != null) setState(() => _error = null);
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

  bool get _fundingReady =>
      !_loadingTreasuries &&
      (widget.allowDirect || (!_loadingClients && !_loadingList)) &&
      _fundingLoadError == null;

  void _submit() {
    if (!_fundingReady) {
      setState(() => _error = 'انتظر لحظة حتى تكتمل خيارات الاستقطاع');
      return;
    }
    final unitPrice = parseAmount(_price.text);
    final quantity = parseAmount(_quantity.text);
    if (_item.text.trim().isEmpty ||
        unitPrice == null ||
        unitPrice <= 0 ||
        quantity == null ||
        quantity <= 0) {
      setState(() => _error = 'أكمل تفاصيل المنتج والعدد والسعر بصورة صحيحة');
      return;
    }
    if (_clients.isNotEmpty && _clientId == null) {
      setState(() => _error = 'اختر العميل الذي تُحسب عليه هذه الصرفية');
      return;
    }
    if (_treasury == null &&
        (_clientId ?? '').isEmpty &&
        widget.initialExpense != null &&
        widget.initialExpense!.settled != true) {
      setState(() => _error =
          'اختر صندوقًا صالحًا للاستقطاع؛ هيّئ صندوق الحساب إن لم يوجد');
      return;
    }
    Navigator.of(context).pop(
      _ExpenseDraft(
        itemName: _item.text.trim(),
        unitPrice: unitPrice,
        quantity: quantity,
        date: _selectedDate,
        partySide: _partySide,
        treasury: _treasury,
        clientId: _clientId ?? '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.initialExpense == null
                  ? 'إضافة مصروف'
                  : 'تعديل عملية الشراء',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _item,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'تفاصيل المنتج'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quantity,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: const [ThousandsSeparatorInputFormatter()],
                    decoration: const InputDecoration(labelText: 'العدد'),
                    onChanged: (_) => _calculate(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _price,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: const [ThousandsSeparatorInputFormatter()],
                    decoration: InputDecoration(
                        labelText: 'السعر بالمفرد',
                        suffixIcon: CalculatorFieldButton(
                            controller: _price, onChanged: _calculate)),
                    onChanged: (_) => _calculate(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _total,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'السعر الكلي (العدد × السعر)',
                suffixText: 'د.ع',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _date,
              readOnly: true,
              onTap: _pickDate,
              decoration: const InputDecoration(
                labelText: 'التاريخ واليوم',
                prefixIcon: Icon(SolarIconsOutline.calendar),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'له', label: Text('من السلفة')),
                  ButtonSegment(value: 'عليه', label: Text('خارج السلفة')),
                ],
                selected: {_partySide},
                onSelectionChanged: (value) =>
                    setState(() => _partySide = value.first),
              ),
            ),
            if (_loadingTreasuries ||
                (!widget.allowDirect && (_loadingClients || _loadingList))) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
              const SizedBox(height: 6),
              Text(
                'يجري تجهيز خيارات الاستقطاع، ويمكنك إكمال تفاصيل المنتج الآن.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (_fundingLoadError != null) ...[
              const SizedBox(height: 12),
              Text(
                _fundingLoadError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
            if (_mobileAdd && _clients.isNotEmpty) ...[
              const SizedBox(height: 12),
              _fundingDropdown(),
            ] else if (!_mobileAdd &&
                (widget.allowDirect || _clients.isNotEmpty)) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey(
                    'expense-client-${_clientId ?? 'pending'}-${_clients.length}'),
                initialValue: _clientId,
                isExpanded: true,
                decoration:
                    const InputDecoration(labelText: 'المصروف على حساب'),
                items: [
                  if (widget.allowDirect)
                    const DropdownMenuItem(
                        value: '', child: Text('مصروف مباشر لي من الصندوق')),
                  ..._clients.map((client) => DropdownMenuItem(
                      value: client.id,
                      child:
                          Text(client.name, overflow: TextOverflow.ellipsis))),
                ],
                onChanged: widget.initialExpense?.settled == true
                    ? null
                    : (value) => setState(() => _chooseClient(value)),
              ),
            ],
            if ((_clientId ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                  'يُخصم المصروف من السلف الموزعة للعميل. لا يُخصم الصندوق الرئيسي مرة ثانية.'),
            ] else if (!_mobileAdd || _clients.isEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<TreasuryRecord>(
                key: ValueKey(
                    'expense-treasury-${_treasury?.id ?? 'pending'}-${_treasuries.length}'),
                isExpanded: true,
                icon: const Icon(SolarIconsOutline.altArrowDown),
                initialValue: _treasury,
                decoration:
                    const InputDecoration(labelText: 'الاستقطاع من الصندوق'),
                items: _treasuries
                    .map((value) => DropdownMenuItem(
                          value: value,
                          child: Text(_fundLabel(value),
                              overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: widget.initialExpense?.settled == true
                    ? null
                    : (value) => setState(() => _treasury = value),
              ),
              if (widget.initialExpense != null &&
                  widget.initialExpense!.treasuryId == null &&
                  !widget.initialExpense!.settled)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                      'هذه العملية القديمة غير مرتبطة بصندوق. عند اختيار صندوق وحفظها يُخصم مبلغها منه.'),
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12)),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _fundingReady ? _submit : null,
                icon: Icon(
                  widget.initialExpense == null
                      ? SolarIconsOutline.addCircle
                      : SolarIconsOutline.diskette,
                ),
                label: Text(
                  widget.initialExpense == null
                      ? 'إضافة المصروف'
                      : 'حفظ التعديل',
                ),
              ),
            ),
          ],
        ),
      );
}

class _SublistDetailsDraft {
  const _SublistDetailsDraft({required this.name, required this.date});

  final String name;
  final DateTime date;
}

class _SublistDetailsForm extends StatefulWidget {
  const _SublistDetailsForm({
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
  State<_SublistDetailsForm> createState() => _SublistDetailsFormState();
}

class _SublistDetailsFormState extends State<_SublistDetailsForm> {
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
      setState(() => _error = 'أدخل اسم القائمة الفرعية');
      return;
    }
    Navigator.of(context).pop(
      _SublistDetailsDraft(
        name: _name.text.trim(),
        date: _selectedDate,
      ),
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
              decoration:
                  const InputDecoration(labelText: 'اسم القائمة الفرعية'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _date,
              readOnly: true,
              onTap: _pickDate,
              decoration: const InputDecoration(
                labelText: 'تاريخ القائمة الفرعية',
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

Future<List<PdfReceiptImage>> _loadAccountPdfReceipts(
  AppRepository repository,
  ReceiptScope scope, {
  required bool isAccountOwner,
}) async {
  final receipts = await repository
      .watchReceipts(scope, isAccountOwner: isAccountOwner)
      .first;
  return Future.wait(
    receipts.map((receipt) async => PdfReceiptImage(
          name: receipt.name,
          bytes: await repository.readReceipt(scope, receipt),
        )),
  );
}

class _ListDetailSummary extends StatelessWidget {
  const _ListDetailSummary(
      {required this.listName,
      required this.total,
      required this.privateList,
      required this.onPreviewPdf,
      this.flat = true});
  final String listName;
  final double total;
  final bool privateList, flat;
  final VoidCallback onPreviewPdf;
  @override
  Widget build(BuildContext context) {
    if (!usesMobileListLayout) {
      return ExpenseListHeroCard(
          flat: flat,
          listName: listName,
          total: total,
          privateList: privateList,
          onPreviewPdf: onPreviewPdf);
    }
    return Row(children: [
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(privateList ? 'إجمالي المصروف الخاص' : 'إجمالي القائمة',
            style: Theme.of(context).textTheme.labelMedium),
        FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(formatAmount(total),
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold)))
      ])),
      IconButton(
          tooltip: 'معاينة ملف PDF',
          onPressed: onPreviewPdf,
          icon: const Icon(SolarIconsOutline.fileDownload))
    ]);
  }
}
