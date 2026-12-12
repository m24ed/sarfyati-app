part of 'financial_commitments_pages.dart';

class DesktopCommitmentCard extends StatelessWidget {
  const DesktopCommitmentCard(this.entry, {super.key});
  final CommitmentCard entry;

  @override
  Widget build(BuildContext context) {
    final total = entry.paidAmount + entry.remaining;
    final progress =
        total <= 0 ? 0.0 : (entry.paidAmount / total).clamp(0.0, 1.0);
    return DesktopGlass(
      radius: 16,
      padding: const EdgeInsets.all(15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconBadge(entry.icon, size: 35),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(entry.title,
                    style: Theme.of(context).textTheme.titleMedium),
                Text(entry.subtitle,
                    style: const TextStyle(
                        color: AppColors.primaryLight, fontSize: 12)),
              ])),
          PopupMenuButton<String>(
            tooltip: 'إجراءات الالتزام',
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('تعديل')),
              if (entry.onUndo != null)
                const PopupMenuItem(
                    value: 'undo', child: Text('التراجع عن آخر دفعة')),
              const PopupMenuItem(value: 'delete', child: Text('حذف')),
            ],
            onSelected: (value) => switch (value) {
              'edit' => entry.onEdit(),
              'undo' => entry.onUndo?.call(),
              _ => entry.onDelete(),
            },
          ),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 20, runSpacing: 8, children: [
          _Amount('المتبقي', entry.remaining),
          _Amount('المسدد', entry.paidAmount),
        ]),
        const SizedBox(height: 10),
        LinearProgressIndicator(
            value: progress,
            minHeight: 5,
            borderRadius: BorderRadius.circular(8),
            color: AppColors.primaryLight),
        const SizedBox(height: 10),
        Wrap(
          spacing: 9,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
                entry.nextDueDate == null
                    ? 'اكتمل التسديد'
                    : formatDate(entry.nextDueDate!),
                style:
                    const TextStyle(color: AppColors.darkMuted, fontSize: 12)),
            if (entry.onPay != null)
              FilledButton.tonalIcon(
                  onPressed: entry.onPay,
                  icon: const Icon(Icons.payments_outlined, size: 17),
                  label: const Text('تسجيل دفعة')),
          ],
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title:
              const Text('الخطة وسجل التسديد', style: TextStyle(fontSize: 13)),
          children: [
            Text(
                'الجدول التقديري: ${entry.totalCount} دفعة · ${formatAmount(entry.payment)} لكل دفعة'),
            const Text('يمكن تسجيل أي مبلغ ضمن المتبقي.'),
            if (entry.notes.isNotEmpty) Text(entry.notes),
            if (entry.payments.isEmpty)
              const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('لا توجد تسديدات مسجلة')),
            for (final payment in entry.payments.reversed)
              ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.receipt_long_outlined, size: 18),
                  title: Text(formatAmount(payment.amount)),
                  subtitle: Text(formatDate(payment.date))),
          ],
        ),
      ]),
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount(this.label, this.amount);
  final String label;
  final double amount;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(color: AppColors.darkMuted, fontSize: 12)),
        Text(formatAmount(amount),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ]);
}
