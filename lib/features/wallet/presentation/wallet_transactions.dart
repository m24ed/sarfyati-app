part of '../wallet_page.dart';

class _WalletHistoryTab extends StatelessWidget {
  const _WalletHistoryTab();

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<WalletRepository>();
    return StreamBuilder<List<WalletTransactionRecord>>(
      stream: repository.watchWalletTransactions(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const EmptyState(
            icon: SolarIconsOutline.cloudCross,
            title: 'تعذر تحميل سجل الحركات',
            message:
                'تعذر الوصول إلى بيانات المحفظة. يجب نشر قواعد Firestore الجديدة ثم إعادة المحاولة.',
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final entries = snapshot.data!;
        if (entries.isEmpty) {
          return const EmptyState(
            icon: SolarIconsOutline.billList,
            title: 'لا توجد حركات مسجلة',
            message: 'ستظهر هنا الإضافات والترحيلات ومشتريات المحفظة الجديدة.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
          itemCount: entries.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            return _WalletHistoryEntry(
                entry: entries[index], repository: repository);
          },
        );
      },
    );
  }
}

class _WalletHistoryEntry extends StatelessWidget {
  const _WalletHistoryEntry(
      {required this.entry, required this.repository, this.glass = false});
  final WalletTransactionRecord entry;
  final WalletRepository repository;
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final credit = entry.isCredit;
    final color = AppColors.foreground(
        context, credit ? AppColors.success : AppColors.danger);
    final title =
        Text(entry.title, style: Theme.of(context).textTheme.titleSmall);
    final amount = Text(
      '${credit ? '+' : '−'} ${formatAmount(entry.amount)}',
      style: TextStyle(color: color, fontWeight: FontWeight.w800),
    );
    final content = Row(
      children: [
        IconBadge(
          credit
              ? SolarIconsOutline.arrowLeftDown
              : entry.isExpense
                  ? SolarIconsOutline.bag
                  : SolarIconsOutline.arrowRightUp,
          color: color,
          size: glass ? 40 : 48,
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (glass)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    title,
                    FittedBox(fit: BoxFit.scaleDown, child: amount)
                  ],
                )
              else
                title,
              const SizedBox(height: 4),
              Text(
                [
                  if (entry.source.isNotEmpty) entry.source,
                  formatDate(entry.date)
                ].join(' • '),
                style: TextStyle(
                  color: glass
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : Theme.of(context).colorScheme.outline,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        if (!glass) amount,
        if (!entry.isExpense &&
            !entry.isSavingsTransfer &&
            entry.type != 'balance_reset')
          IconButton(
            tooltip: 'حذف الحركة',
            onPressed: () => _deleteEntry(repository, entry),
            icon: const Icon(SolarIconsOutline.trashBinMinimalistic),
          ),
      ],
    );
    if (!glass) return SoftCard(child: content);
    return _WalletGlass(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 12),
        child: content,
      ),
    );
  }

  Future<void> _deleteEntry(
    WalletRepository repository,
    WalletTransactionRecord entry,
  ) async {
    final isTransferredFromTreasury = entry.type == 'transfer_from_treasury';
    final confirmed = await confirmAction(
      title: 'حذف حركة المحفظة؟',
      message: isTransferredFromTreasury
          ? 'سيُخصم المبلغ من المحفظة ويُحذف نهائياً، ولن يعود إلى الصندوق.'
          : 'سيتم عكس أثر هذه الحركة على الأرصدة المرتبطة ثم حذفها.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await repository.deleteWalletTransaction(entry);
      showSuccess(
        isTransferredFromTreasury
            ? 'تم حذف المبلغ نهائياً من المحفظة'
            : 'تم حذف الحركة وتحديث الرصيد',
      );
    } catch (error) {
      showFailure(error);
    }
  }
}
