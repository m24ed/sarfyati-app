import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/desktop_glass.dart';

class DesktopCommitmentsView extends StatelessWidget {
  const DesktopCommitmentsView({
    super.key,
    required this.receivable,
    required this.payable,
    required this.groups,
    required this.onAdd,
  });

  final double receivable, payable;
  final List<(String label, List<Widget> rows)> groups;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => ListView(
        children: [
          DesktopGlass(
              padding: const EdgeInsets.all(18),
              child: Wrap(
                spacing: 36,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  _CommitmentTotal('المبالغ التي لي', receivable,
                      Icons.call_received, AppColors.successLight),
                  _CommitmentTotal('الالتزامات عليّ', payable, Icons.call_made,
                      AppColors.dangerLight),
                ],
              )),
          if (groups.isEmpty) ...[
            const SizedBox(height: 14),
            DesktopEmptyPanel(
                icon: Icons.event_note_outlined,
                title: 'لا توجد عمليات مسجلة',
                message:
                    'أضف دينًا أو قسطًا أو سلفة لتتابع موعد الدفعة والمتبقي.',
                action: FilledButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add),
                    label: const Text('التزام جديد'))),
          ],
          for (final (label, rows) in groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
              child: Text('$label · ${rows.length}',
                  style: Theme.of(context).textTheme.titleLarge),
            ),
            LayoutBuilder(builder: (context, box) {
              final columns = box.maxWidth >= 1220
                  ? 3
                  : box.maxWidth >= 710
                      ? 2
                      : 1;
              final width = (box.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(spacing: 12, runSpacing: 12, children: [
                for (final row in rows) SizedBox(width: width, child: row),
              ]);
            }),
          ],
        ],
      );
}

class _CommitmentTotal extends StatelessWidget {
  const _CommitmentTotal(this.label, this.amount, this.icon, this.color);
  final String label;
  final double amount;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: AppColors.darkMuted)),
          Text(formatAmount(amount),
              style: Theme.of(context).textTheme.headlineSmall),
        ]),
      ]);
}
