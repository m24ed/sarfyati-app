part of 'account_detail_page.dart';

class _MobileAccountFigures extends StatefulWidget {
  const _MobileAccountFigures(
      {required this.total,
      required this.distributed,
      required this.count,
      required this.overBudget,
      required this.onPdf});
  final double total, distributed;
  final int count;
  final bool overBudget;
  final VoidCallback onPdf;
  @override
  State<_MobileAccountFigures> createState() => _MobileAccountFiguresState();
}

class _MobileAccountFiguresState extends State<_MobileAccountFigures> {
  bool visible = true;
  String amount(double value) => visible ? formatAmount(value) : '••••';
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('مجموع الصرفيات',
                    style: Theme.of(context).textTheme.labelMedium),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(amount(widget.total),
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: widget.overBudget
                                    ? AppColors.dangerLight
                                    : Colors.white)))
              ])),
          IconButton(
              tooltip: 'معاينة تقرير الحساب PDF',
              onPressed: widget.onPdf,
              icon: const Icon(SolarIconsOutline.fileDownload)),
          IconButton(
              tooltip: visible ? 'إخفاء الأرقام' : 'إظهار الأرقام',
              onPressed: () => setState(() => visible = !visible),
              icon: Icon(visible
                  ? SolarIconsOutline.eye
                  : SolarIconsOutline.eyeClosed))
        ]),
        Wrap(spacing: 20, runSpacing: 3, children: [
          Text('السلف الموزعة  ${amount(widget.distributed)}'),
          Text('عدد القوائم  ${widget.count}')
        ]),
      ]);
}
