import 'package:flutter/material.dart';
import '../../../../core/errors/save_error_message.dart';
import '../../domain/savings_form_inputs.dart';
import '../widgets/savings_form_frame.dart';

class SavingsMemberForm extends StatefulWidget {
  const SavingsMemberForm({super.key, required this.onSave});
  final Future<void> Function(String, bool) onSave;
  @override
  State<SavingsMemberForm> createState() => _SavingsMemberFormState();
}

class _SavingsMemberFormState extends State<SavingsMemberForm> {
  final value = TextEditingController();
  bool virtual = false, saving = false;
  String? error;
  @override
  void dispose() {
    value.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final input = SavingsMemberInput.fromForm(value.text, isVirtual: virtual);
      await widget.onSave(input.value, input.isVirtual);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = saveErrorMessage(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SavingsFormFrame(
          title: 'إضافة مشارك',
          saving: saving,
          error: error,
          onSave: save,
          children: [
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('مشارك افتراضي بدون حساب'),
                value: virtual,
                onChanged: (v) => setState(() {
                      virtual = v;
                      value.clear();
                    })),
            TextField(
                controller: value,
                maxLength: virtual ? 80 : 254,
                keyboardType:
                    virtual ? TextInputType.name : TextInputType.emailAddress,
                decoration: InputDecoration(
                    labelText: virtual ? 'اسم المشارك' : 'بريد المستخدم')),
            Text(virtual
                ? 'مساهماته تُخصم من محفظتك بصفتك المالك. هذا الاسم لا يمنح وصولًا للتطبيق.'
                : 'ستظهر الحصالة لهذا البريد داخل التطبيق بعد تأكيده. سيتمكن صاحبه من رؤية جميع المساهمات وتسجيل مساهمته؛ لا تُرسل رسالة بريد تلقائية.')
          ]);
}
