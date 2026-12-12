import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/desktop_glass.dart';

class DesktopAccountSummary extends StatefulWidget {
  const DesktopAccountSummary({
    super.key,
    required this.expenses,
    required this.advances,
    required this.received,
    required this.lists,
    required this.onPdf,
  });
  final double expenses, advances, received;
  final int lists;
  final VoidCallback onPdf;

  @override
  State<DesktopAccountSummary> createState() => _DesktopAccountSummaryState();
}

class _DesktopAccountSummaryState extends State<DesktopAccountSummary> {
  bool visible = true;

  @override
  Widget build(BuildContext context) => DesktopGlass(
        radius: 15,
        padding: const EdgeInsets.all(12),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(
                child: Text('ملخص الحساب',
                    style: TextStyle(fontWeight: FontWeight.w700))),
            IconButton(
              tooltip: visible ? 'إخفاء المبالغ' : 'إظهار المبالغ',
              onPressed: () => setState(() => visible = !visible),
              visualDensity: VisualDensity.compact,
              icon: Icon(
                  visible
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18),
            ),
            IconButton(
                tooltip: 'تقرير PDF',
                onPressed: widget.onPdf,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18)),
          ]),
          const Text('مجموع الصرفيات',
              style: TextStyle(color: AppColors.darkMuted, fontSize: 12)),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  visible ? formatAmount(widget.expenses) : '••••••',
                  style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      color: widget.expenses > widget.received
                          ? AppColors.dangerLight
                          : AppColors.primaryLight),
                )),
          ),
          const Divider(height: 18),
          for (final (label, amount) in [
            ('القوائم', '${widget.lists}'),
            (
              'السلف الموزعة',
              visible ? formatAmount(widget.advances) : '••••••'
            ),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(
                    child: Text(label,
                        style: const TextStyle(
                            color: AppColors.darkMuted, fontSize: 11))),
                Flexible(
                    child:
                        FittedBox(fit: BoxFit.scaleDown, child: Text(amount))),
              ]),
            ),
        ]),
      );
}
