import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;

import '../../core/utils/formatters.dart';
import 'dashboard_period.dart';
import 'dashboard_style.dart';

class CashFlowChart extends StatelessWidget {
  const CashFlowChart(
      {super.key, required this.activity, required this.period});
  final PeriodActivity activity;
  final DashboardPeriod period;

  @override
  Widget build(BuildContext context) {
    final buckets = activity.buckets;
    final peak = buckets.fold(
        0.0,
        (peak, b) =>
            math.max(peak, math.max(b.incoming.abs(), b.outgoing.abs())));
    final hasNegative = buckets.any((b) => b.incoming < 0 || b.outgoing < 0);
    final labels =
        DateFormat(period == DashboardPeriod.week ? 'd/M' : 'MMM', 'ar');
    final compactAmount = NumberFormat.compact(locale: 'en');
    final interval = peak / 4;
    final lines = [
      _series(DeskColors.income, buckets.map((b) => b.incoming)),
      _series(DeskColors.coral, buckets.map((b) => b.outgoing)),
    ];
    return DeskPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            Text('التدفق النقدي',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            Wrap(spacing: 14, children: [
              _Legend('الوارد', DeskColors.income),
              _Legend('الصادر', DeskColors.coral),
            ]),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
            height: 228,
            child: peak == 0
                ? const Center(
                    child: Text('لا توجد حركة نقدية في هذه الفترة',
                        style: TextStyle(color: DeskColors.muted)))
                : Directionality(
                    textDirection: TextDirection.ltr,
                    child: LayoutBuilder(builder: (context, box) {
                      final labelStep = math.max(
                          1, (buckets.length * 43 / box.maxWidth).ceil());
                      return LineChart(
                          LineChartData(
                            minX: 0,
                            maxX: (buckets.length - 1).toDouble(),
                            minY: hasNegative ? -peak : 0,
                            maxY: peak,
                            clipData: const FlClipData.all(),
                            borderData: FlBorderData(show: false),
                            gridData: FlGridData(
                                drawVerticalLine: false,
                                horizontalInterval: interval,
                                getDrawingHorizontalLine: (_) => const FlLine(
                                    color: DeskColors.line,
                                    strokeWidth: 1,
                                    dashArray: [3, 4])),
                            titlesData: FlTitlesData(
                              topTitles: const AxisTitles(),
                              rightTitles: const AxisTitles(),
                              leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                showTitles: true,
                                interval: interval,
                                reservedSize: 46,
                                getTitlesWidget: (v, _) => Text(
                                    compactAmount.format(v),
                                    style: const TextStyle(
                                        fontSize: 10, color: DeskColors.muted)),
                              )),
                              bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                showTitles: true,
                                interval: 1,
                                reservedSize: 30,
                                getTitlesWidget: (v, _) {
                                  final i = v.round();
                                  if (i % labelStep != 0) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                      padding: const EdgeInsets.only(top: 9),
                                      child: Text(
                                          labels.format(buckets[i].start),
                                          style: const TextStyle(
                                              fontSize: 10,
                                              color: DeskColors.muted)));
                                },
                              )),
                            ),
                            lineBarsData: lines,
                            lineTouchData: LineTouchData(
                              touchTooltipData: LineTouchTooltipData(
                                fitInsideHorizontally: true,
                                fitInsideVertically: true,
                                getTooltipColor: (_) => DeskColors.rail,
                                getTooltipItems: (spots) => [
                                  for (final (i, spot) in spots.indexed)
                                    LineTooltipItem(
                                      i == 0
                                          ? '${labels.format(buckets[spot.x.round()].start)}\n'
                                          : '',
                                      const TextStyle(
                                          color: DeskColors.muted,
                                          fontSize: 11),
                                      textAlign: TextAlign.right,
                                      children: [
                                        TextSpan(
                                          text:
                                              '${spot.barIndex == 0 ? 'وارد' : 'صادر'}  ${formatAmount(spot.y)}',
                                          style: TextStyle(
                                              color: spot.bar.color,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 12),
                                        )
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                          duration: Duration.zero);
                    }))),
      ]),
    );
  }

  LineChartBarData _series(Color color, Iterable<double> values) =>
      LineChartBarData(
        spots: [
          for (final (i, value) in values.indexed) FlSpot(i.toDouble(), value)
        ],
        isCurved: true,
        preventCurveOverShooting: true,
        color: color,
        barWidth: 2.5,
        isStrokeCapRound: true,
        dotData: const FlDotData(show: false),
        belowBarData: BarAreaData(
            show: true,
            applyCutOffY: true,
            cutOffY: 0,
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  color.withValues(alpha: .17),
                  color.withValues(alpha: .015)
                ])),
      );
}

class ActivityBreakdown extends StatelessWidget {
  const ActivityBreakdown(this.activity, {super.key});
  final PeriodActivity activity;
  @override
  Widget build(BuildContext context) {
    final groups = activity.counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return DeskPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('توزيع العمليات',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
      Text('${activity.count} عملية خلال الفترة',
          style: const TextStyle(color: DeskColors.muted, fontSize: 12)),
      const SizedBox(height: 16),
      if (groups.isEmpty)
        const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Center(child: Text('لا توجد عمليات خلال الفترة'))),
      if (groups.isNotEmpty)
        ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Row(children: [
              for (final g in groups)
                Expanded(
                    flex: g.value,
                    child: Container(height: 12, color: DeskColors.kind(g.key)))
            ])),
      const SizedBox(height: 10),
      for (final group in groups)
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              _Legend(group.key.label, DeskColors.kind(group.key)),
              const Spacer(),
              Text('${group.value}',
                  style: const TextStyle(fontWeight: FontWeight.w600))
            ])),
    ]));
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.label, this.color);
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(color: DeskColors.muted, fontSize: 12))
      ]);
}
