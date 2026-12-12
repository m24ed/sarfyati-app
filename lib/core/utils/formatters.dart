export '../finance/amount_parser.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

final _amountFormat = NumberFormat('#,##0.##', 'en_US');
final _dateFormat = DateFormat('EEEE، d MMMM yyyy', 'ar');

String formatAmount(num value) => '${_amountFormat.format(value)} د.ع';
String formatClientBalance(num balance) =>
    balance < 0 ? 'يطلب ${formatAmount(balance.abs())}' : formatAmount(balance);
String formatEditableAmount(num value) => _amountFormat.format(value);
String formatDate(DateTime value) => _dateFormat.format(value);

class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  const ThousandsSeparatorInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text.replaceAll(',', '').replaceAll('٬', '');
    if (raw.isEmpty) return newValue.copyWith(text: '');
    if (!RegExp(r'^\d+(\.\d{0,2})?$').hasMatch(raw)) return oldValue;

    final parts = raw.split('.');
    final integer = int.tryParse(parts.first) ?? 0;
    final formattedInteger =
        NumberFormat.decimalPattern('en_US').format(integer);
    final formatted =
        parts.length == 2 ? '$formattedInteger.${parts[1]}' : formattedInteger;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
