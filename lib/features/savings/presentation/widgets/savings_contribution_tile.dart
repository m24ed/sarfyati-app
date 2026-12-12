import 'package:flutter/material.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/ui_kit.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_models.dart';

class SavingsContributionTile extends StatelessWidget {
  const SavingsContributionTile(this.entry, {super.key});
  final SavingsContribution entry;
  @override
  Widget build(BuildContext context) {
    return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: SoftCard(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(formatAmount(entry.amountMinor / 100),
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
          Text('مساهمة: ${entry.participantName}'),
          Text(formatDate(entry.date)),
          Text('سجّلها: ${entry.actorName}',
              style: Theme.of(context).textTheme.bodySmall),
          if (entry.note.isNotEmpty) Text(entry.note)
        ])));
  }
}
