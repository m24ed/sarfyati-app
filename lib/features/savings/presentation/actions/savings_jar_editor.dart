import 'package:flutter/material.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_models.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_repository.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../forms/savings_jar_form.dart';

Future<void> showSavingsJarEditor(BuildContext context, SavingsRepository repo,
    [SharedSavings? jar]) async {
  final actor = repo.currentUser!.uid;
  final id = jar?.id ?? repo.newSavingsJarId();
  await showAppBottomSheet<void>(
      context: context,
      isDismissible: false,
      builder: (_) => SavingsJarForm(
          initial: jar,
          onSave: (data) =>
              repo.saveSavingsJarDraft(actor, id, data, isNew: jar == null)));
}
