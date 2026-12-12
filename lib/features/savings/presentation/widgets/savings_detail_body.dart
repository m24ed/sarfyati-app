import 'package:flutter/material.dart';
import '../state/savings_detail_data.dart';
import 'savings_summary_card.dart';
import 'savings_member_tile.dart';
import 'savings_contribution_tile.dart';

class SavingsDetailBody extends StatelessWidget {
  const SavingsDetailBody(
      {super.key,
      required this.data,
      required this.onEdit,
      required this.onContribute,
      required this.onMembers,
      required this.onArchive,
      required this.onRevoke});
  final SavingsDetailData data;
  final VoidCallback onEdit, onContribute, onMembers;
  final VoidCallback? onArchive;
  final ValueChanged<String>? onRevoke;
  @override
  Widget build(BuildContext context) {
    final jar = data.jar,
        isOwner = data.isOwner,
        contributions = data.contributions;
    return ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 50),
        children: [
          SavingsSummaryCard(data: data, onEdit: isOwner ? onEdit : null),
          const SizedBox(height: 12),
          FilledButton.icon(
              onPressed: jar.archived ? null : onContribute,
              icon: const Icon(Icons.add),
              label: const Text('تسجيل مساهمة')),
          if (isOwner)
            OutlinedButton.icon(
                onPressed: onMembers,
                icon: const Icon(Icons.person_add_alt),
                label: const Text('إضافة مشارك')),
          const SizedBox(height: 16),
          const Text('المشاركون ومساهماتهم',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          for (final member in data.names.entries)
            SavingsMemberTile(data: data, member: member, onRevoke: onRevoke),
          const Divider(),
          Text('سجل المساهمات (${contributions.length})',
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (contributions.isEmpty)
            const Padding(
                padding: EdgeInsets.all(24),
                child: Text('لا توجد مساهمات بعد.')),
          for (final entry in contributions) SavingsContributionTile(entry),
          if (isOwner) ...[
            const SizedBox(height: 24),
            TextButton(
                onPressed: onArchive,
                child:
                    Text(jar.archived ? 'إعادة فتح الحصالة' : 'أرشفة الحصالة'))
          ],
        ]);
  }
}
