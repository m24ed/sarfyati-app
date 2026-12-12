/// Local arithmetic only. Percent is postfix: 10% = 0.10.
/// No code evaluation, network calls, or financial writes.
double evaluateCalculator(String expression) {
  final parser = _CalculatorParser(expression);
  final value = parser.expression();
  if (parser.index != parser.input.length ||
      !value.isFinite ||
      value.abs() > 1000000000000) {
    throw const FormatException('راجع العملية أو استخدم مبلغًا أصغر');
  }
  return value == 0 ? 0 : value;
}

class _CalculatorParser {
  _CalculatorParser(String text)
      : input = text
            .replaceAll(' ', '')
            .replaceAll('×', '*')
            .replaceAll('÷', '/')
            .replaceAll('−', '-') {
    if (input.isEmpty || input.length > 160) {
      throw const FormatException('أكمل العملية الحسابية');
    }
  }
  final String input;
  int index = 0;
  bool take(String token) {
    if (index < input.length && input[index] == token) {
      index++;
      return true;
    }
    return false;
  }

  double expression() {
    var value = term();
    while (index < input.length) {
      if (take('+')) {
        value += term();
      } else if (take('-')) {
        value -= term();
      } else {
        break;
      }
    }
    return value;
  }

  double term() {
    var value = number();
    while (index < input.length) {
      if (take('*')) {
        value *= number();
      } else if (take('/')) {
        final divisor = number();
        if (divisor == 0) {
          throw const FormatException('لا يمكن القسمة على صفر');
        }
        value /= divisor;
      } else {
        break;
      }
    }
    return value;
  }

  double number() {
    final negative = take('-');
    final start = index;
    while (index < input.length && RegExp(r'[0-9.]').hasMatch(input[index])) {
      index++;
    }
    final value = double.tryParse(input.substring(start, index));
    if (value == null || !value.isFinite) {
      throw const FormatException('أكمل العملية الحسابية');
    }
    var result = negative ? -value : value;
    if (take('%')) result /= 100;
    return result;
  }
}
