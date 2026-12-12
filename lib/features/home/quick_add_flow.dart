import '../notes/notes_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/controllers/session_controller.dart';
import '../../core/models/domain_models.dart';
import '../../core/widgets/calculator_sheet.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';
import '../accounts/accounts_page.dart';
import '../accounts/list_detail_page.dart';
import '../commitments/commitments_page.dart';
import '../treasury/received_advance_dialog.dart';
import '../wallet/wallet_page.dart';

enum QuickAddAction {
  note,
  expense,
  walletExpense,
  deposit,
  account,
  advance,
  commitment,
  calculator,
  receipts
}

Future<void> runQuickAdd(BuildContext context, QuickAddAction action) async {
  final session = Get.find<SessionController>();
  final repo = Get.find<AppRepository>();
  final profile = session.profile.value;
  if (profile == null) return;
  bool active() => context.mounted && session.profile.value?.uid == profile.uid;
  try {
    switch (action) {
      case QuickAddAction.note:
        await showNoteEditor(context);
        return;
      case QuickAddAction.calculator:
        await Get.to(() => const CalculatorPage());
        return;
      case QuickAddAction.account:
        await showCreateAccountDialog(context, repo, profile);
        return;
      case QuickAddAction.deposit:
        await showWalletDepositDialog(context, repo);
        return;
      case QuickAddAction.commitment:
        await const CommitmentsPage().showCreateDialog(context, repo);
        return;
      case QuickAddAction.walletExpense:
      case QuickAddAction.receipts:
        final list = await showQuickChoice<ExpenseListRecord>(
          context: context,
          title: action == QuickAddAction.receipts
              ? 'اختر قائمة الفواتير'
              : 'اختر قائمة المشتريات',
          subtitle: 'المحفظة الشخصية',
          stream: repo.watchWalletLists(),
          label: (item) => item.name,
          emptyMessage: 'لا توجد قوائم مشتريات. أنشئ قائمة من المحفظة أولًا.',
        );
        if (list == null || !context.mounted || !active()) return;
        if (action == QuickAddAction.walletExpense) {
          await showWalletExpenseDialog(context, repo, list);
        } else {
          await Get.to(() => WalletListDetailPage(list: list));
        }
        return;
      case QuickAddAction.expense:
      case QuickAddAction.advance:
        final account = await showQuickChoice<FinancialAccount>(
          context: context,
          title: 'اختر الحساب المالي',
          subtitle: 'حدد الحساب الذي تريد تسجيل العملية فيه',
          stream: repo.watchAccounts(profile).map((items) {
            final available = items.where((a) => !a.archived).toList();
            final selected = session.selectedAccount.value?.id;
            available.sort((a, b) => a.id == selected
                ? -1
                : b.id == selected
                    ? 1
                    : a.name.compareTo(b.name));
            return available;
          }),
          label: (item) => item.name,
          emptyMessage:
              'لا توجد حسابات نشطة متاحة. يمكنك إنشاء حساب من الإضافة السريعة.',
        );
        if (account == null || !context.mounted || !active()) return;
        if (action == QuickAddAction.advance) {
          await showAddReceivedAdvanceDialog(
              context: context, account: account, repository: repo);
          return;
        }
        final kind = await showAppBottomSheet<ListKind>(
            context: context,
            builder: (sheet) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                        title: Text(account.name),
                        subtitle: const Text('اختر نوع القائمة')),
                    for (final type in ListKind.values)
                      ListTile(
                          leading: Icon(type == ListKind.regular
                              ? Icons.list_alt
                              : Icons.lock_outline),
                          title: Text(type == ListKind.regular
                              ? 'القوائم العامة'
                              : 'القوائم الخاصة'),
                          onTap: () => Navigator.pop(sheet, type)),
                  ],
                ));
        if (kind == null || !context.mounted || !active()) return;
        final list = await showQuickChoice<ExpenseListRecord>(
          context: context,
          title: 'اختر قائمة المصروف',
          subtitle: account.name,
          stream: repo
              .watchLists(account.id, profile,
                  kind: kind, isAccountOwner: account.ownerUid == profile.uid)
              .map((items) => items
                  .where((item) =>
                      account.ownerUid == profile.uid ||
                      item.createdByUid == profile.uid ||
                      item.isSharedWith(profile))
                  .toList()),
          label: (item) => item.name,
          emptyMessage:
              'لا توجد قوائم متاحة للإضافة من هذا النوع. أنشئ قائمة داخل الحساب أو اختر نوعًا آخر.',
        );
        if (list == null || !context.mounted || !active()) return;
        await showExpenseDialog(account: account, list: list, repository: repo);
    }
  } catch (error) {
    if (active()) showFailure(error);
  }
}

/// Selection stays subscribed to the existing permission-scoped repository.
Future<T?> showQuickChoice<T>({
  required BuildContext context,
  required String title,
  required String subtitle,
  required Stream<List<T>> stream,
  required String Function(T) label,
  required String emptyMessage,
}) =>
    showAppBottomSheet<T>(
        context: context,
        builder: (sheet) => SizedBox(
              height: MediaQuery.sizeOf(sheet).height * .6,
              child: Column(children: [
                ListTile(
                    title: Text(title,
                        style: Theme.of(sheet).textTheme.titleLarge),
                    subtitle: Text(subtitle),
                    trailing: IconButton(
                        tooltip: 'إلغاء الاختيار',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(sheet))),
                Expanded(
                    child: StreamBuilder<List<T>>(
                        stream: stream,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return const Center(
                                child: Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Text(
                                        'تعذر تحميل الخيارات. تحقق من الاتصال والصلاحية ثم أعد المحاولة.')));
                          }
                          if (!snapshot.hasData) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }
                          final items = snapshot.data!;
                          if (items.isEmpty) {
                            return Center(
                                child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Text(emptyMessage,
                                        textAlign: TextAlign.center)));
                          }
                          return ListView.separated(
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (_, index) => ListTile(
                                title: Text(label(items[index])),
                                trailing: const Icon(Icons.chevron_left),
                                onTap: () =>
                                    Navigator.pop(sheet, items[index])),
                          );
                        })),
              ]),
            ));
