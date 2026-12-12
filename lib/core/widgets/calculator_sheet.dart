import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../utils/calculator.dart';
import '../utils/formatters.dart';
import 'ui_kit.dart';

Future<double?> showAmountCalculator(BuildContext context,
    {String initialValue = ''}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showAppBottomSheet<double>(
    context: context,
    builder: (_) =>
        CalculatorPanel(initialValue: initialValue, useResult: true),
  );
}

/// Shared field action: merely fills the field; its existing form owns saving.
class CalculatorFieldButton extends StatelessWidget {
  const CalculatorFieldButton(
      {super.key, required this.controller, this.onChanged});
  final TextEditingController controller;
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'حاسبة السعر',
        icon:
            const Icon(Icons.calculate_outlined, color: AppColors.primaryLight),
        onPressed: () async {
          final result = await showAmountCalculator(context,
              initialValue: controller.text);
          if (!context.mounted || result == null) return;
          controller.value = TextEditingValue(
            text: formatEditableAmount(result),
            selection: TextSelection.collapsed(
                offset: formatEditableAmount(result).length),
          );
          onChanged?.call();
        },
      );
}

class CalculatorPage extends StatelessWidget {
  const CalculatorPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الحاسبة')),
        body: const SafeArea(child: Center(child: CalculatorPanel())),
      );
}

class CalculatorPanel extends StatefulWidget {
  const CalculatorPanel(
      {super.key, this.initialValue = '', this.useResult = false});
  final String initialValue;
  final bool useResult;
  @override
  State<CalculatorPanel> createState() => _CalculatorPanelState();
}

class _CalculatorPanelState extends State<CalculatorPanel> {
  String _expression = '';
  String? _error;
  bool _evaluated = false;
  @override
  void initState() {
    super.initState();
    final initial = parseAmount(widget.initialValue);
    if (initial != null && initial.isFinite && initial.abs() <= 1000000000000) {
      _expression =
          initial.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
      // Opening on an existing price allows replacing it with the first digit.
      _evaluated = true;
    }
  }

  double? get _result {
    try {
      return evaluateCalculator(_expression);
    } on FormatException {
      return null;
    }
  }

  void _press(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      _error = null;
      if (key == 'AC') {
        _expression = '';
        _evaluated = false;
        return;
      }
      if (key == '⌫') {
        if (_expression.isNotEmpty) {
          _expression = _expression.substring(0, _expression.length - 1);
        }
        _evaluated = false;
        return;
      }
      if (key == '=') {
        try {
          final result = evaluateCalculator(_expression);
          _expression = result
              .toStringAsFixed(8)
              .replaceAll('-', '−')
              .replaceFirst(RegExp(r'\.?0+$'), '');
          _evaluated = true;
        } on FormatException catch (error) {
          _error = error.message;
        }
        return;
      }
      if (_expression.length >= 150) {
        _error = 'العملية طويلة؛ احسب النتيجة أولًا';
        return;
      }
      if ('+−×÷'.contains(key)) {
        if (_expression.isEmpty) {
          if (key == '−') _expression = key;
          return;
        }
        if ('+−×÷'.contains(_expression[_expression.length - 1])) {
          _expression = _expression.substring(0, _expression.length - 1);
        }
        _expression += key;
      } else if (key == '%') {
        if (_expression.isNotEmpty && RegExp(r'[0-9]$').hasMatch(_expression)) {
          _expression += key;
        }
      } else if (key == '±') {
        final match = RegExp(r'[0-9.]+%?$').firstMatch(_expression);
        if (match == null) return;
        final start = match.start;
        final unary = start > 0 &&
            _expression[start - 1] == '−' &&
            (start == 1 || '+−×÷'.contains(_expression[start - 2]));
        _expression = unary
            ? _expression.replaceRange(start - 1, start, '')
            : _expression.replaceRange(start, start, '−');
      } else {
        if (_evaluated) _expression = '';
        if (_expression.endsWith('%')) return;
        final last = _expression.split(RegExp(r'[+−×÷]')).last;
        if (key == '.') {
          if (last.contains('.')) return;
          if (last.isEmpty) _expression += '0';
        }
        _expression += key;
      }
      _evaluated = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final scheme = Theme.of(context).colorScheme;
    const keys = [
      'AC',
      '⌫',
      '%',
      '÷',
      '7',
      '8',
      '9',
      '×',
      '4',
      '5',
      '6',
      '−',
      '1',
      '2',
      '3',
      '+',
      '±',
      '0',
      '.',
      '='
    ];
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const IconBadge(Icons.calculate_outlined),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('احسبها بسهولة',
                      style: Theme.of(context).textTheme.titleLarge),
                  Text(
                      widget.useResult
                          ? 'النتيجة تُستخدم كسعر مفرد'
                          : 'مساحة صغيرة لحساباتك اليومية',
                      style: TextStyle(
                          color: scheme.onSurfaceVariant, fontSize: 12)),
                ])),
            if (widget.useResult)
              IconButton(
                  tooltip: 'إغلاق الحاسبة',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close)),
          ]),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: AppColors.financeGradient),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                  color: AppColors.primaryLight.withValues(alpha: .2)),
            ),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('العملية الحسابية',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: .65),
                      fontSize: 11)),
              const SizedBox(height: 10),
              SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Text(_expression.isEmpty ? '0' : _expression,
                      key: const ValueKey('calculator-expression'),
                      textDirection: TextDirection.ltr,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 24))),
              const SizedBox(height: 14),
              const Divider(color: Color(0xFF303D61)),
              const SizedBox(height: 8),
              Semantics(
                  liveRegion: true,
                  child: Text(
                      result == null ? '—' : formatEditableAmount(result),
                      key: const ValueKey('calculator-result'),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                          color: AppColors.primaryLight,
                          fontSize: 32,
                          fontWeight: FontWeight.w600))),
            ]),
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!, style: TextStyle(color: scheme.error))),
          Directionality(
              textDirection: TextDirection.ltr,
              child: GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.4,
                children: keys.map((key) {
                  final operator = '+−×÷%±'.contains(key);
                  return FilledButton(
                    key: ValueKey('calculator-key-$key'),
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: key == '='
                          ? AppColors.primary
                          : operator
                              ? AppColors.darkPrimaryTint
                              : scheme.surfaceContainerHigh,
                      foregroundColor: key == '='
                          ? Colors.white
                          : key == 'AC'
                              ? AppColors.dangerLight
                              : operator
                                  ? AppColors.primaryLight
                                  : scheme.onSurface,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () => _press(key),
                    child: key == '⌫'
                        ? const Icon(Icons.backspace_outlined,
                            semanticLabel: 'حذف آخر رقم')
                        : Text(key,
                            semanticsLabel: key == 'AC'
                                ? 'مسح الكل'
                                : key == '±'
                                    ? 'تغيير الإشارة'
                                    : key,
                            style: const TextStyle(fontSize: 23)),
                  );
                }).toList(),
              )),
          const SizedBox(height: 12),
          Text('النسبة % تقسم الرقم على 100 • النتائج تُقرّب إلى منزلتين',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
          const SizedBox(height: 14),
          SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: result == null ||
                        (widget.useResult &&
                            double.parse(result.toStringAsFixed(2)) <= 0)
                    ? null
                    : () {
                        if (widget.useResult) {
                          Navigator.pop(
                              context, double.parse(result.toStringAsFixed(2)));
                        } else {
                          Clipboard.setData(ClipboardData(
                              text: formatEditableAmount(result)));
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تم نسخ النتيجة')));
                        }
                      },
                icon: Icon(widget.useResult
                    ? Icons.check_rounded
                    : Icons.copy_outlined),
                label:
                    Text(widget.useResult ? 'استخدام النتيجة' : 'نسخ النتيجة'),
              )),
        ]),
      ),
    );
  }
}
