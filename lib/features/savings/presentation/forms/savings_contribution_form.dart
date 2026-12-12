import 'package:flutter/material.dart';
import '../../../../core/errors/save_error_message.dart';
import '../../domain/savings_form_inputs.dart';
import '../widgets/savings_form_frame.dart';
import '../../../../core/utils/formatters.dart';

class SavingsContributionForm extends StatefulWidget {
  const SavingsContributionForm(
      {super.key, required this.participants, required this.onSave});
  final Map<String, String> participants;
  final Future<void> Function(String, int, DateTime, String) onSave;
  @override
  State<SavingsContributionForm> createState() =>
      _SavingsContributionFormState();
}

class _SavingsContributionFormState extends State<SavingsContributionForm> {
  final amount = TextEditingController(), note = TextEditingController();
  late String participant = widget.participants.keys.first;
  DateTime date = DateUtils.dateOnly(DateTime.now());
  bool saving = false;
  String? error;
  @override
  void dispose() {
    amount.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final input = SavingsContributionInput.fromForm(
        participantKey: participant,
        amountText: amount.text,
        date: date,
        note: note.text,
      );
      await widget.onSave(
          input.participantKey, input.amountMinor, input.date, input.note);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = saveErrorMessage(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SavingsFormFrame(
          title: 'تسجيل مساهمة',
          saving: saving,
          error: error,
          onSave: save,
          children: [
            DropdownButtonFormField<String>(
                initialValue: participant,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'صاحب المساهمة'),
                items: widget.participants.entries
                    .map((e) => DropdownMenuItem(
                        value: e.key,
                        child: Text(e.value, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (v) => setState(() => participant = v!)),
            TextField(
                controller: amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [ThousandsSeparatorInputFormatter()],
                decoration: const InputDecoration(labelText: 'المبلغ المدخر')),
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تاريخ المساهمة'),
                subtitle: Text(formatDate(date)),
                onTap: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now());
                  if (d != null && mounted) setState(() => date = d);
                }),
            TextField(
                controller: note,
                maxLength: 500,
                decoration:
                    const InputDecoration(labelText: 'ملاحظة (اختياري)')),
            const Text(
                'عند التأكيد يُخصم هذا المبلغ من محفظتك ويُضاف للحصالة بعملية واحدة. للمشارك الافتراضي: التمويل من محفظة المالك.')
          ]);
}
