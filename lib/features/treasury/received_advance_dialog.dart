import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';

import '../../core/models/domain_models.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';

Future<bool> showAddReceivedAdvanceDialog({
  required BuildContext context,
  required FinancialAccount account,
  required AppRepository repository,
}) async {
  final input = await showReceivedAdvanceInputDialog(context);
  if (input == null) return false;

  try {
    await repository.addReceivedAdvance(
      accountId: account.id,
      personOrSource: input.source,
      amount: input.amount,
      date: input.date,
    );
    showSuccess('تمت إضافة السلفة إلى الصندوق');
    return true;
  } catch (error) {
    showFailure(error);
    return false;
  }
}

Future<ReceivedAdvanceInput?> showReceivedAdvanceInputDialog(
        BuildContext context,
        {ReceivedAdvanceInput? initial,
        String title = 'إضافة سلفة مستلمة',
        String sourceLabel = 'اسم الشخص أو المصدر',
        String submitLabel = 'إضافة'}) =>
    showAppBottomSheet<ReceivedAdvanceInput>(
      context: context,
      builder: (_) => _ReceivedAdvanceDialog(
        initial: initial,
        title: title,
        sourceLabel: sourceLabel,
        submitLabel: submitLabel,
      ),
    );

Future<double?> showTransferAmountDialog(
  BuildContext context, {
  String title = 'ترحيل إلى المحفظة',
  String destination = 'المحفظة الشخصية',
}) =>
    showAppBottomSheet<double>(
      context: context,
      builder: (_) => _TransferAmountDialog(
        title: title,
        destination: destination,
      ),
    );

class ReceivedAdvanceInput {
  const ReceivedAdvanceInput({
    required this.source,
    required this.amount,
    required this.date,
  });

  final String source;
  final double amount;
  final DateTime date;
}

class _ReceivedAdvanceDialog extends StatefulWidget {
  const _ReceivedAdvanceDialog({
    this.initial,
    required this.title,
    required this.sourceLabel,
    required this.submitLabel,
  });
  final ReceivedAdvanceInput? initial;
  final String title;
  final String sourceLabel;
  final String submitLabel;

  @override
  State<_ReceivedAdvanceDialog> createState() => _ReceivedAdvanceDialogState();
}

class _ReceivedAdvanceDialogState extends State<_ReceivedAdvanceDialog> {
  final _sourceController = TextEditingController();
  final _amountController = TextEditingController();
  late final TextEditingController _dateController;
  late DateTime _selectedDate;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _sourceController.text = widget.initial?.source ?? '';
    if (widget.initial != null) {
      _amountController.text = formatEditableAmount(widget.initial!.amount);
    }
    _selectedDate = widget.initial?.date ?? DateTime.now();
    _dateController = TextEditingController(text: formatDate(_selectedDate));
  }

  @override
  void dispose() {
    _sourceController.dispose();
    _amountController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showAppDatePickerBottomSheet(
      context: context,
      initialDate: _selectedDate,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _selectedDate = picked;
      _dateController.text = formatDate(picked);
    });
  }

  void _submit() {
    final source = _sourceController.text.trim();
    final amount = parseAmount(_amountController.text);
    if (source.isEmpty || amount == null || amount <= 0) {
      setState(() {
        _errorText = 'أدخل اسم الشخص أو المصدر ومبلغًا صحيحًا';
      });
      return;
    }
    Navigator.of(context).pop(
      ReceivedAdvanceInput(
        source: source,
        amount: amount,
        date: _selectedDate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 18),
            TextField(
              controller: _sourceController,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: widget.sourceLabel,
                prefixIcon: const Icon(SolarIconsOutline.userRounded),
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
            const SizedBox(height: 13),
            TextField(
              controller: _amountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [ThousandsSeparatorInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'المبلغ',
                suffixText: 'د.ع',
                prefixIcon: Icon(SolarIconsOutline.banknote),
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
            const SizedBox(height: 13),
            TextField(
              controller: _dateController,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'التاريخ',
                prefixIcon: Icon(SolarIconsOutline.calendar),
              ),
              onTap: _pickDate,
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _submit,
                    icon: const Icon(SolarIconsOutline.addCircle),
                    label: Text(widget.submitLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

class _TransferAmountDialog extends StatefulWidget {
  const _TransferAmountDialog({
    required this.title,
    required this.destination,
  });
  final String title;
  final String destination;

  @override
  State<_TransferAmountDialog> createState() => _TransferAmountDialogState();
}

class _TransferAmountDialogState extends State<_TransferAmountDialog> {
  final _amountController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = parseAmount(_amountController.text);
    if (amount == null || amount <= 0) {
      setState(() => _errorText = 'أدخل مبلغًا صحيحًا');
      return;
    }
    Navigator.of(context).pop(amount);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 18),
            TextField(
              controller: _amountController,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [ThousandsSeparatorInputFormatter()],
              decoration: InputDecoration(
                labelText: 'المبلغ المالي',
                suffixText: 'د.ع',
                prefixIcon: const Icon(SolarIconsOutline.banknote),
                errorText: _errorText,
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const IconBadge(SolarIconsOutline.wallet),
              title: const Text('وجهة الترحيل'),
              subtitle: Text(widget.destination),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _submit,
                    child: const Text('ترحيل'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}
