import 'package:flutter/material.dart';
import '../../../../core/utils/formatters.dart';
import '../state/savings_detail_data.dart';

class SavingsMemberTile extends StatelessWidget {
  const SavingsMemberTile(
      {super.key, required this.data, required this.member, this.onRevoke});
  final SavingsDetailData data;
  final MapEntry<String, String> member;
  final ValueChanged<String>? onRevoke;
  @override
  Widget build(BuildContext context) {
    final isCurrent = data.currentParticipants.containsKey(member.key);
    return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(member.key.startsWith('virtual:')
            ? Icons.person_outline
            : Icons.person),
        title: Text(member.value),
        subtitle: Text(
            '${formatAmount((data.byPerson[member.key] ?? 0) / 100)}${member.key.startsWith('virtual:') ? ' • مشارك افتراضي' : ''}${!isCurrent ? ' • وصول سابق' : ''}'),
        trailing: data.isOwner && member.key.startsWith('email:') && isCurrent
            ? IconButton(
                onPressed: onRevoke == null
                    ? null
                    : () => onRevoke!(member.key.substring(6)),
                icon: const Icon(Icons.person_remove_outlined),
                tooltip: 'إزالة الوصول')
            : null);
  }
}
