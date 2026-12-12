import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';
import '../../core/utils/formatters.dart';

class TreasuryOverview extends StatefulWidget {
  const TreasuryOverview(
      {super.key,
      required this.balance,
      required this.received,
      required this.granted});
  final double balance, received, granted;
  @override
  State<TreasuryOverview> createState() => _TreasuryOverviewState();
}

class _TreasuryOverviewState extends State<TreasuryOverview> {
  bool _visible = true;
  Widget metric(String label, double value) => Expanded(
          child: Column(children: [
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 8),
        FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(_visible ? formatAmount(value) : '••••••',
                textDirection: value < 0 ? TextDirection.ltr : null,
                style: TextStyle(
                    color: _visible && value < 0
                        ? const Color(0xFFFCA5A5)
                        : Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700))),
      ]));
  @override
  Widget build(BuildContext context) => Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Flexible(
              child: Text('الصندوق الرئيسي',
                  style: TextStyle(color: Colors.white70, fontSize: 14))),
          IconButton(
              tooltip: _visible ? 'إخفاء الرصيد' : 'إظهار الرصيد',
              onPressed: () => setState(() => _visible = !_visible),
              icon: Icon(
                  _visible
                      ? SolarIconsOutline.eye
                      : SolarIconsOutline.eyeClosed,
                  color: Colors.white70,
                  size: 20)),
        ]),
        const SizedBox(height: 6),
        const Text('مجموع السلف المستلمة',
            style: TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 10),
        FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(_visible ? formatAmount(widget.received) : '••••••',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 38,
                    fontWeight: FontWeight.w800))),
        const SizedBox(height: 26),
        Row(children: [
          metric('رصيد الحساب', widget.balance),
          Container(
              width: 1,
              height: 40,
              color: Colors.white24,
              margin: const EdgeInsets.symmetric(horizontal: 14)),
          metric('صادر الحساب', widget.granted)
        ]),
      ]);
}
