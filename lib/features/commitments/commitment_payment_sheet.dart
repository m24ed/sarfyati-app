import '../../core/utils/commitment_payments.dart';
import 'package:flutter/material.dart';
import '../../core/models/financial_commitment_models.dart';
import '../../core/utils/formatters.dart';
import 'financial_commitments_pages.dart';

class CommitmentPaymentSheet extends StatefulWidget {
  const CommitmentPaymentSheet(
      {super.key,
      required this.title,
      required this.remaining,
      required this.paymentId,
      required this.onSave});
  final String title, paymentId;
  final double remaining;
  final Future<void> Function(CommitmentPayment payment) onSave;
  @override
  State<CommitmentPaymentSheet> createState() => _CommitmentPaymentSheetState();
}

class _CommitmentPaymentSheetState extends State<CommitmentPaymentSheet> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(CommitmentPayment(
          id: widget.paymentId,
          amount: parseAmount(_amount.text)!,
          date: _date));
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() => _error =
            'تعذر تسجيل الدفعة. ${error.toString().replaceFirst('Exception: ', '')}');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !_saving,
      child: FormSheet(
          title: 'تسجيل تسديد — ${widget.title}',
          formKey: _form,
          children: [
            Text('المتبقي: ${formatAmount(widget.remaining)}'),
            TextFormField(
                controller: _amount,
                enabled: !_saving,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [ThousandsSeparatorInputFormatter()],
                decoration: const InputDecoration(
                    labelText: 'مبلغ التسديد الفعلي', hintText: 'أدخل المبلغ'),
                validator: (value) {
                  final amount = parseAmount(value ?? '');
                  if (amount == null || !amount.isFinite || amount <= 0) {
                    return 'أدخل مبلغًا أكبر من صفر';
                  }
                  if (amount > paymentMoney(widget.remaining) + 0.000001) {
                    return 'المبلغ أكبر من المتبقي';
                  }
                  return null;
                }),
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_month),
                title: const Text('تاريخ التسديد'),
                subtitle: Text(formatDate(_date)),
                onTap: _saving
                    ? null
                    : () async {
                        final date = await showDatePicker(
                            context: context,
                            initialDate: _date,
                            firstDate: DateTime(1900),
                            lastDate: DateUtils.dateOnly(DateTime.now()));
                        if (date != null && mounted) {
                          setState(() => _date = date);
                        }
                      }),
            const Text(
                'يمكن تسديد جزء من الدفعة أو مبلغ أكبر منها ضمن المتبقي.'),
            if (_error != null)
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            if (_saving)
              const Text('جارٍ تأكيد التسديد… يلزم اتصال بالإنترنت.'),
            FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check),
                label: Text(_saving ? 'جارٍ التسجيل' : 'تأكيد التسديد')),
            OutlinedButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: const Text('إلغاء')),
          ]));
}
