import 'package:flutter/material.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_repository.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_models.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../forms/savings_contribution_form.dart';
import '../forms/savings_member_form.dart';

class SavingsDetailActions {
  SavingsDetailActions(this.repo, this.actor, this.action);
  final SavingsRepository repo;
  final String actor;
  final Future<void> Function(Future<void> Function()) action;
  Future<void> contribute(BuildContext context, SharedSavings jar) async {
    final id = repo.newSavingsContributionId(jar.id);
    final isOwner = jar.ownerUid == actor;
    final options = isOwner
        ? Map<String, String>.fromEntries(
            jar.participants.entries.where((e) => !e.key.startsWith('email:')))
        : <String, String>{
            'email:${savingsEmail(repo.currentUser?.email ?? '')}':
                repo.currentUser?.displayName ?? 'مساهمتي'
          };
    await showAppBottomSheet<void>(
        context: context,
        isDismissible: false,
        builder: (_) => SavingsContributionForm(
            participants: options,
            onSave: (key, amount, date, note) => repo.recordContribution(
                actor, jar.id, id,
                participantKey: key,
                amountMinor: amount,
                date: date,
                note: note)));
  }

  Future<void> members(BuildContext context, SharedSavings jar) async {
    await showAppBottomSheet<void>(
        context: context,
        isDismissible: false,
        builder: (_) => SavingsMemberForm(
            onSave: (value, virtual) =>
                repo.addParticipant(actor, jar.id, value, isVirtual: virtual)));
  }

  Future<void> revoke(SharedSavings jar, String email) async {
    if (await confirmAction(
        title: 'إزالة وصول المشارك؟',
        message:
            'سيفقد $email الوصول للحصالة، وتبقى مساهماته السابقة في السجل.',
        confirmLabel: 'إزالة الوصول',
        danger: true)) {
      await action(() => repo.removeParticipant(actor, jar.id, email));
    }
  }

  Future<void> toggleArchive(SharedSavings jar) async {
    if (await confirmAction(
        title: jar.archived ? 'إعادة فتح الحصالة؟' : 'أرشفة الحصالة؟',
        message: jar.archived
            ? 'يمكن للمشاركين تسجيل مساهمات جديدة.'
            : 'يتوقف تسجيل المساهمات وتبقى البيانات محفوظة.',
        confirmLabel: jar.archived ? 'إعادة فتح' : 'أرشفة')) {
      await action(() => repo.setArchived(actor, jar.id, !jar.archived));
    }
  }
}
