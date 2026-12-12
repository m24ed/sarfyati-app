import 'package:flutter/material.dart';

import 'dashboard_activity.dart';
import 'dashboard_charts.dart';
import 'dashboard_period.dart';
import 'dashboard_style.dart';
import 'overview_side_panels.dart';

class DashboardOverview extends StatefulWidget {
  const DashboardOverview(
    this.data, {
    super.key,
    required this.onJournal,
    required this.fundPanel,
    this.onWallet,
    this.onAccounts,
    this.onDeposit,
    this.primaryAction,
  });

  final DashboardSnapshot data;
  final VoidCallback onJournal;
  final VoidCallback? onWallet, onAccounts, onDeposit;
  final Widget? primaryAction;
  final Widget fundPanel;

  @override
  State<DashboardOverview> createState() => _DashboardOverviewState();
}

class _DashboardOverviewState extends State<DashboardOverview> {
  DashboardPeriod period = DashboardPeriod.halfYear;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final activity = PeriodActivity(data.entries, period, DateTime.now());
    return LayoutBuilder(builder: (context, box) {
      final sideBySide = box.maxWidth >= 815;
      final sideWidth = box.maxWidth >= 1200 ? 314.0 : 265.0;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 14,
          runSpacing: 8,
          children: [
            Text('نظرة عامة',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                SegmentedButton<DashboardPeriod>(
                  showSelectedIcon: false,
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 10)),
                  ),
                  segments: [
                    for (final value in DashboardPeriod.values)
                      ButtonSegment(value: value, label: Text(value.label)),
                  ],
                  selected: {period},
                  onSelectionChanged: (value) =>
                      setState(() => period = value.single),
                ),
                if (widget.primaryAction != null) widget.primaryAction!,
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (sideBySide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _mainArea(data, activity)),
            const SizedBox(width: 12),
            SizedBox(width: sideWidth, child: _activityColumn(data)),
          ])
        else ...[
          OverviewBalances(data,
              onWallet: widget.onWallet, onDeposit: widget.onDeposit),
          const SizedBox(height: 12),
          _mainArea(data, activity),
          const SizedBox(height: 12),
          RecentActivityPanel(data.entries, onJournal: widget.onJournal),
        ],
      ]);
    });
  }

  Widget _activityColumn(DashboardSnapshot data) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        OverviewBalances(data,
            onWallet: widget.onWallet, onDeposit: widget.onDeposit),
        const SizedBox(height: 12),
        RecentActivityPanel(data.entries, onJournal: widget.onJournal),
      ]);

  Widget _mainArea(DashboardSnapshot data, PeriodActivity activity) {
    final chart = CashFlowChart(activity: activity, period: period);
    final funds = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.fundPanel,
        if (widget.onAccounts != null)
          TextButton(
            onPressed: widget.onAccounts,
            child: const Text('عرض الحسابات المالية'),
          ),
      ],
    );
    final breakdown = ActivityBreakdown(activity);
    final commitments = OverviewCommitments(data);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      MetricGrid([
        AmountCard('الوارد خلال الفترة', activity.incoming, Icons.south_west,
            DeskColors.income,
            footer:
                '${activity.counts[ActivityKind.incoming] ?? 0} عملية واردة'),
        AmountCard('صافي الحركة', activity.net, Icons.balance_outlined,
            DeskColors.brand,
            footer: 'الوارد − الصادر'),
        AmountCard('الصادر خلال الفترة', activity.outgoing, Icons.north_east,
            DeskColors.coral,
            footer:
                '${activity.counts[ActivityKind.outgoing] ?? 0} عملية صادرة'),
      ]),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < 580) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                chart,
                const SizedBox(height: 12),
                funds,
                const SizedBox(height: 12),
                commitments,
                const SizedBox(height: 12),
                breakdown,
              ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: box.maxWidth >= 800 ? 226 : 184,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [funds, const SizedBox(height: 12), breakdown]),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [chart, const SizedBox(height: 12), commitments])),
        ]);
      }),
    ]);
  }
}
