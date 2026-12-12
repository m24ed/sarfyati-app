import 'package:flutter/material.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../state/savings_detail_data.dart';
import 'savings_purpose_icon.dart';

class SavingsSummaryCard extends StatelessWidget {
  const SavingsSummaryCard({super.key, required this.data, this.onEdit});
  final SavingsDetailData data;
  final VoidCallback? onEdit;
  @override
  Widget build(BuildContext context) {
    final jar = data.jar, total = data.total;
    return SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(savingsIcon(jar.purpose), size: 36),
        const SizedBox(width: 12),
        Expanded(
            child: Text(jar.title,
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.bold))),
        if (onEdit != null)
          IconButton(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'تعديل الحصالة')
      ]),
      const SizedBox(height: 16),
      const Text('المجموع المسجل'),
      Text(formatAmount(total / 100),
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
      if (jar.targetMinor > 0) ...[
        const SizedBox(height: 12),
        LinearProgressIndicator(
            value: data.progress,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8)),
        const SizedBox(height: 8),
        Text('الهدف: ${formatAmount(jar.targetMinor / 100)}'),
        Text(total >= jar.targetMinor
            ? 'وصلتم للهدف 🎉'
            : 'المتبقي: ${formatAmount((jar.targetMinor - total) / 100)}')
      ],
      if (jar.targetDate != null)
        Text('الموعد المستهدف: ${formatDate(jar.targetDate!)}'),
      if (jar.detail.isNotEmpty)
        Padding(
            padding: const EdgeInsets.only(top: 12), child: Text(jar.detail)),
      if (jar.archived) const Text('الحصالة مؤرشفة؛ سجل المساهمات محفوظ')
    ]));
  }
}
