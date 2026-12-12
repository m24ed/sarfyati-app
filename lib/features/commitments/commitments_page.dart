import 'commitment_payment_sheet.dart';
import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/models/financial_commitment_models.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/ui_kit.dart';
import '../../core/widgets/desktop_detail_workspace.dart';
import 'desktop_commitments_view.dart';
import '../../data/app_repository.dart';
import 'financial_commitments_pages.dart';

enum CommitmentOperationType { debt, installment, advance }

class CommitmentsPage extends StatelessWidget {
  const CommitmentsPage({super.key, this.operationType});
  final CommitmentOperationType? operationType;
  @override
  Widget build(BuildContext context) {
    final repo = Get.find<AppRepository>();
    final title = switch (operationType) {
      CommitmentOperationType.debt => 'الديون',
      CommitmentOperationType.installment => 'الأقساط',
      CommitmentOperationType.advance => 'السلف',
      null => 'الديون والأقساط'
    };
    final body = StreamBuilder<List<DebtRecord>>(
      stream: repo.watchDebts(),
      builder: (context, debtSnapshot) =>
          StreamBuilder<List<InstallmentPlanRecord>>(
        stream: repo.watchInstallmentPlans(),
        builder: (context, planSnapshot) {
          if (debtSnapshot.hasError || planSnapshot.hasError) {
            return const EmptyState(
                icon: SolarIconsOutline.cloudCross,
                title: 'تعذر تحميل العمليات',
                message: 'تحقق من الاتصال ثم أعد المحاولة.');
          }
          if (!debtSnapshot.hasData || !planSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final debts = debtSnapshot.data!
              .where((item) => switch (operationType) {
                    CommitmentOperationType.debt => !item.isAdvance,
                    CommitmentOperationType.advance => item.isAdvance,
                    CommitmentOperationType.installment => false,
                    null => true
                  })
              .toList();
          final plans = operationType == null ||
                  operationType == CommitmentOperationType.installment
              ? planSnapshot.data!
              : <InstallmentPlanRecord>[];
          final regularDebts = debts.where((item) => !item.isAdvance).toList();
          final advances = debts.where((item) => item.isAdvance).toList();
          final receivable = debts
              .where((item) => item.direction == DebtDirection.owedToMe)
              .fold<double>(0, (sum, item) => sum + item.remainingAmount);
          final payable = debts
                  .where((item) => item.direction == DebtDirection.iOwe)
                  .fold<double>(0, (sum, item) => sum + item.remainingAmount) +
              plans.fold<double>(0, (sum, item) => sum + item.remainingAmount);

          if (isDesktopDashboard) {
            return DesktopCommitmentsView(
              receivable: receivable,
              payable: payable,
              onAdd: () => showCreateDialog(context, repo),
              groups: [
                if (regularDebts.isNotEmpty)
                  (
                    'الديون',
                    [
                      for (final item in regularDebts)
                        _debtCard(context, repo, item)
                    ]
                  ),
                if (advances.isNotEmpty)
                  (
                    'السلف',
                    [
                      for (final item in advances)
                        _debtCard(context, repo, item)
                    ]
                  ),
                if (plans.isNotEmpty)
                  (
                    'الأقساط',
                    [for (final item in plans) _planCard(context, repo, item)]
                  ),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
            children: [
              CommitmentSummary(
                  firstLabel: 'المبالغ التي لي',
                  firstValue: receivable,
                  secondLabel: 'الالتزامات عليّ',
                  secondValue: payable,
                  icon: SolarIconsOutline.wallet),
              if (regularDebts.isNotEmpty) ...[
                const SizedBox(height: 24),
                const SectionTitle('الديون'),
                const SizedBox(height: 10),
                ...regularDebts.map((item) => _debtCard(context, repo, item)),
              ],
              if (advances.isNotEmpty) ...[
                const SizedBox(height: 24),
                const SectionTitle('السلف'),
                const SizedBox(height: 10),
                ...advances.map((item) => _debtCard(context, repo, item)),
              ],
              if (plans.isNotEmpty) ...[
                const SizedBox(height: 24),
                const SectionTitle('الأقساط'),
                const SizedBox(height: 10),
                ...plans.map((item) => _planCard(context, repo, item)),
              ],
              if (debts.isEmpty && plans.isEmpty) ...[
                const SizedBox(height: 24),
                const EmptyState(
                    icon: SolarIconsOutline.calendarDate,
                    title: 'لا توجد عمليات مسجلة',
                    message: 'أضف دينًا أو قسطًا أو سلفة وحدد جدول التسديد.'),
              ],
            ],
          );
        },
      ),
    );
    if (isDesktopDashboard) {
      return DesktopFeaturePage(
        title: title,
        section: 'إدارة الالتزامات',
        body: body,
        actions: [
          FilledButton.icon(
              onPressed: () => showCreateDialog(context, repo),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('عملية جديدة')),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: body,
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () => showCreateDialog(context, repo),
          icon: const Icon(SolarIconsOutline.addCircle),
          label: const Text('عملية جديدة')),
    );
  }

  Widget _debtCard(BuildContext context, AppRepository repo, DebtRecord item) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: CommitmentCard(
          title: item.partyName,
          subtitle: item.isAdvance
              ? (item.direction == DebtDirection.owedToMe
                  ? 'سلفة أعطيتها'
                  : 'سلفة استلمتها')
              : (item.direction == DebtDirection.owedToMe
                  ? 'دين لي عنده'
                  : 'دين عليّ له'),
          icon: item.isAdvance
              ? SolarIconsOutline.banknote
              : SolarIconsOutline.handShake,
          remaining: item.remainingAmount,
          paidAmount: item.paidAmount,
          payments: item.payments,
          payment: item.installmentAmount,
          paidCount: item.completedInstallments,
          totalCount: item.installmentCount,
          nextDueDate: item.nextDueDate,
          notes: item.notes,
          onPay: item.isCompleted
              ? null
              : () => _pay(context, repo,
                  id: item.id,
                  title: item.partyName,
                  remaining: item.remainingAmount,
                  isPlan: false),
          onUndo: item.payments.isEmpty
              ? null
              : () => _undo(repo,
                  id: item.id, isPlan: false, payment: item.payments.last),
          onEdit: () => _editDebt(context, repo, item, item.isAdvance),
          onDelete: () => _deleteDebt(repo, item),
        ),
      );

  Widget _planCard(BuildContext context, AppRepository repo,
          InstallmentPlanRecord item) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: CommitmentCard(
          title: item.itemName,
          subtitle:
              item.merchantName.isEmpty ? 'قسط' : 'قسط من ${item.merchantName}',
          icon: SolarIconsOutline.bag,
          remaining: item.remainingAmount,
          paidAmount: item.paidAmount,
          payments: item.payments,
          payment: item.installmentAmount,
          paidCount: item.completedInstallments,
          totalCount: item.installmentCount,
          nextDueDate: item.nextDueDate,
          notes: item.downPayment > 0
              ? 'الدفعة الأولى: ${formatAmount(item.downPayment)}${item.notes.isEmpty ? '' : '\n${item.notes}'}'
              : item.notes,
          onPay: item.isCompleted
              ? null
              : () => _pay(context, repo,
                  id: item.id,
                  title: item.itemName,
                  remaining: item.remainingAmount,
                  isPlan: true),
          onUndo: item.payments.isEmpty
              ? null
              : () => _undo(repo,
                  id: item.id, isPlan: true, payment: item.payments.last),
          onEdit: () => _editPlan(context, repo, item),
          onDelete: () => _deletePlan(repo, item),
        ),
      );

  Future<void> _pay(BuildContext context, AppRepository repo,
      {required String id,
      required String title,
      required double remaining,
      required bool isPlan}) async {
    final owner = repo.uid;
    final paymentId = repo.users.doc().id;
    final saved = await showAppBottomSheet<bool>(
        isDismissible: false,
        context: context,
        builder: (_) => CommitmentPaymentSheet(
            title: title,
            remaining: remaining,
            paymentId: paymentId,
            onSave: (payment) => repo.recordCommitmentPayment(
                ownerUid: owner, id: id, isPlan: isPlan, payment: payment)));
    if (saved == true) showSuccess('تم تسجيل مبلغ التسديد وتاريخه');
  }

  Future<void> _undo(AppRepository repo,
      {required String id,
      required bool isPlan,
      required CommitmentPayment payment}) async {
    final owner = repo.uid;
    if (!await confirmAction(
        title: 'التراجع عن آخر دفعة؟',
        message:
            'سيُعاد مبلغ ${formatAmount(payment.amount)} إلى المتبقي. تاريخ الدفعة: ${formatDate(payment.date)}',
        confirmLabel: 'تراجع',
        danger: true)) {
      return;
    }
    try {
      await repo.undoCommitmentPayment(
          ownerUid: owner, id: id, isPlan: isPlan, paymentId: payment.id);
      showSuccess('تم التراجع عن الدفعة');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> showCreateDialog(
      BuildContext context, AppRepository repo) async {
    final type = operationType ??
        await showAppBottomSheet<CommitmentOperationType>(
            context: context, builder: (_) => const _OperationTypeSheet());
    if (!context.mounted || type == null) return;
    if (type == CommitmentOperationType.installment) {
      await _editPlan(context, repo, null);
    } else {
      await _editDebt(
          context, repo, null, type == CommitmentOperationType.advance);
    }
  }

  Future<void> _editDebt(BuildContext context, AppRepository repo,
      DebtRecord? item, bool isAdvance) async {
    final draft = await showAppBottomSheet<DebtDraft>(
        context: context,
        builder: (_) => DebtForm(initial: item, isAdvance: isAdvance));
    if (draft == null) return;
    try {
      await repo.saveDebt(
          id: item?.id,
          partyName: draft.partyName,
          amount: draft.amount,
          direction: draft.direction,
          startDate: draft.startDate,
          durationMonths: draft.durationMonths,
          intervalMonths: draft.intervalMonths,
          notes: draft.notes,
          isAdvance: isAdvance);
      showSuccess(item == null
          ? (isAdvance ? 'تمت إضافة السلفة' : 'تمت إضافة الدين')
          : 'تم حفظ التعديل');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _editPlan(BuildContext context, AppRepository repo,
      InstallmentPlanRecord? item) async {
    final draft = await showAppBottomSheet<InstallmentDraft>(
        context: context, builder: (_) => InstallmentForm(initial: item));
    if (draft == null) return;
    try {
      await repo.saveInstallmentPlan(
          id: item?.id,
          itemName: draft.itemName,
          merchantName: draft.merchantName,
          totalAmount: draft.totalAmount,
          downPayment: draft.downPayment,
          startDate: draft.startDate,
          durationMonths: draft.durationMonths,
          intervalMonths: draft.intervalMonths,
          notes: draft.notes);
      showSuccess(item == null ? 'تمت إضافة القسط' : 'تم حفظ التعديل');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _deleteDebt(AppRepository repo, DebtRecord item) async {
    final label = item.isAdvance ? 'السلفة' : 'الدين';
    if (!await confirmAction(
        title: 'حذف $label؟',
        message: 'سيتم حذف سجل ${item.partyName} وتقدم دفعاته.',
        confirmLabel: 'حذف',
        danger: true)) {
      return;
    }
    try {
      await repo.deleteDebt(item.id);
      showSuccess('تم حذف $label');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _deletePlan(
      AppRepository repo, InstallmentPlanRecord item) async {
    if (!await confirmAction(
        title: 'حذف القسط؟',
        message: 'سيتم حذف ${item.itemName} وتقدم دفعاته.',
        confirmLabel: 'حذف',
        danger: true)) {
      return;
    }
    try {
      await repo.deleteInstallmentPlan(item.id);
      showSuccess('تم حذف القسط');
    } catch (error) {
      showFailure(error);
    }
  }
}

class _OperationTypeSheet extends StatelessWidget {
  const _OperationTypeSheet();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('نوع العملية الجديدة',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text('اختر النوع ثم أدخل المبلغ وجدول التسديد.'),
              const SizedBox(height: 16),
              _TypeTile(
                  icon: SolarIconsOutline.handShake,
                  title: 'دين',
                  subtitle: 'مبلغ لي عند شخص أو عليّ له',
                  onTap: () =>
                      Navigator.of(context).pop(CommitmentOperationType.debt)),
              const SizedBox(height: 10),
              _TypeTile(
                  icon: SolarIconsOutline.bag,
                  title: 'قسط',
                  subtitle: 'مشتريات مع دفعة أولى وجدول أقساط',
                  onTap: () => Navigator.of(context)
                      .pop(CommitmentOperationType.installment)),
              const SizedBox(height: 10),
              _TypeTile(
                  icon: SolarIconsOutline.banknote,
                  title: 'سلفة',
                  subtitle: 'سلفة أعطيتها أو استلمتها',
                  onTap: () => Navigator.of(context)
                      .pop(CommitmentOperationType.advance)),
            ]),
      );
}

class _TypeTile extends StatelessWidget {
  const _TypeTile(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SoftCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          IconBadge(icon),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(subtitle)
              ])),
          const Icon(SolarIconsOutline.altArrowLeft),
        ]),
      );
}
