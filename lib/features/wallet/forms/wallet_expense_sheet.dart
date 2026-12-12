part of '../wallet_page.dart';

class _WalletExpenseSheet extends StatefulWidget {
  const _WalletExpenseSheet({this.initial});
  final ExpenseRecord? initial;

  @override
  State<_WalletExpenseSheet> createState() => _WalletExpenseSheetState();
}

class _WalletExpenseSheetState extends State<_WalletExpenseSheet> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  DateTime _date = DateTime.now();
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _name.text = initial.itemName;
      _price.text = formatEditableAmount(initial.unitPrice);
      _quantity.text = formatEditableAmount(initial.quantity);
      _date = initial.date;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.initial == null ? 'إضافة مشتريات' : 'تعديل المشتريات',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'التفاصيل'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _price,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: const [
                      ThousandsSeparatorInputFormatter(),
                    ],
                    decoration: InputDecoration(
                        labelText: 'السعر المفرد',
                        suffixIcon: CalculatorFieldButton(controller: _price)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _quantity,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'العدد'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const IconBadge(SolarIconsOutline.calendarDate),
              title: const Text('التاريخ'),
              subtitle: Text(formatDate(_date)),
              onTap: () async {
                final selected = await showDatePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                  initialDate: _date,
                );
                if (selected != null) setState(() => _date = selected);
              },
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!,
                    style: const TextStyle(color: AppColors.danger)),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submit,
                child: Text(widget.initial == null ? 'إضافة' : 'حفظ التعديل'),
              ),
            ),
          ],
        ),
      );

  void _submit() {
    final price = parseAmount(_price.text) ?? 0;
    final quantity = parseAmount(_quantity.text) ?? 0;
    if (_name.text.trim().isEmpty || price <= 0 || quantity <= 0) {
      setState(() => _error = 'أدخل التفاصيل والسعر والعدد بصورة صحيحة');
      return;
    }
    Navigator.of(context).pop(
      WalletExpenseDraft(
        name: _name.text.trim(),
        unitPrice: price,
        quantity: quantity,
        date: _date,
      ),
    );
  }
}
