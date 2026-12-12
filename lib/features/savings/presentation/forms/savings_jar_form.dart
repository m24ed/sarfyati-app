import '../../domain/savings_jar_draft.dart';
import 'package:flutter/material.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_models.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/errors/save_error_message.dart';
import '../widgets/savings_form_frame.dart';
import '../widgets/savings_purpose_icon.dart';

class SavingsJarForm extends StatefulWidget {
  const SavingsJarForm({super.key, this.initial, required this.onSave});
  final SharedSavings? initial;
  final Future<void> Function(SavingsJarDraft) onSave;
  @override
  State<SavingsJarForm> createState() => _SavingsJarFormState();
}

class _SavingsJarFormState extends State<SavingsJarForm> {
  late final title = TextEditingController(text: widget.initial?.title ?? '');
  late final detail = TextEditingController(text: widget.initial?.detail ?? '');
  late final target = TextEditingController(
      text: widget.initial == null || widget.initial!.targetMinor == 0
          ? ''
          : formatEditableAmount(widget.initial!.targetMinor / 100));
  late String purpose = widget.initial?.purpose ?? 'travel';
  late DateTime? date = widget.initial?.targetDate;
  bool saving = false;
  String? error;
  @override
  void dispose() {
    title.dispose();
    detail.dispose();
    target.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await widget.onSave(SavingsJarDraft.fromForm(
        title: title.text,
        detail: detail.text,
        purpose: purpose,
        targetText: target.text,
        targetDate: date,
      ));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = saveErrorMessage(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SavingsFormFrame(
          title:
              widget.initial == null ? 'حصالة مشتركة جديدة' : 'تعديل الحصالة',
          saving: saving,
          error: error,
          onSave: save,
          children: [
            TextField(
                controller: title,
                maxLength: 100,
                decoration: const InputDecoration(
                    labelText: 'اسم الحصالة',
                    hintText: 'مثلًا: سفرتنا القادمة')),
            DropdownButtonFormField<String>(
                initialValue: purpose,
                decoration: const InputDecoration(labelText: 'الغرض'),
                items: savingsPurposes.entries
                    .map((e) => DropdownMenuItem(
                        value: e.key,
                        child: Row(children: [
                          Icon(savingsIcon(e.key), size: 22),
                          const SizedBox(width: 8),
                          Text(e.value)
                        ])))
                    .toList(),
                onChanged: (v) => setState(() => purpose = v!)),
            TextField(
                controller: target,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [ThousandsSeparatorInputFormatter()],
                decoration: const InputDecoration(
                    labelText: 'المبلغ المستهدف (اختياري)')),
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('الموعد المستهدف (اختياري)'),
                subtitle: Text(date == null ? 'غير محدد' : formatDate(date!)),
                onTap: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: date ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2120));
                  if (d != null && mounted) setState(() => date = d);
                },
                trailing: date == null
                    ? const Icon(Icons.calendar_month)
                    : IconButton(
                        onPressed: () => setState(() => date = null),
                        icon: const Icon(Icons.close))),
            TextField(
                controller: detail,
                maxLength: 2000,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'تفاصيل الهدف')),
            const Text('كل مشارك يرى سجل الحصالة ويدفع من محفظته بنفسه.')
          ]);
}
