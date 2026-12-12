import 'dashboard_activity.dart';

enum DashboardPeriod {
  week('أسبوع'),
  halfYear('٦ أشهر'),
  year('سنة');

  const DashboardPeriod(this.label);
  final String label;
}

class FlowBucket {
  FlowBucket(this.start);
  final DateTime start;
  double incoming = 0, outgoing = 0;
}

class PeriodActivity {
  PeriodActivity(
      List<ActivityEntry> entries, DashboardPeriod period, DateTime today) {
    final daily = period == DashboardPeriod.week;
    final count = switch (period) {
      DashboardPeriod.week => 7,
      DashboardPeriod.halfYear => 6,
      DashboardPeriod.year => 12
    };
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    for (var i = 0; i < count; i++) {
      buckets.add(FlowBucket(daily
          ? DateTime(today.year, today.month, today.day - count + 1 + i)
          : DateTime(today.year, today.month - count + 1 + i)));
    }
    for (final e in entries) {
      final d = e.date.toLocal();
      if (d.isBefore(buckets.first.start) || !d.isBefore(tomorrow)) continue;
      counts.update(e.kind, (n) => n + 1, ifAbsent: () => 1);
      final index = daily
          ? DateTime.utc(d.year, d.month, d.day)
              .difference(DateTime.utc(buckets.first.start.year,
                  buckets.first.start.month, buckets.first.start.day))
              .inDays
          : (d.year - buckets.first.start.year) * 12 +
              d.month -
              buckets.first.start.month;
      if (e.kind == ActivityKind.incoming) {
        incoming += e.amount;
        buckets[index].incoming += e.amount;
      }
      if (e.kind == ActivityKind.outgoing) {
        outgoing += e.amount;
        buckets[index].outgoing += e.amount;
      }
    }
  }
  final buckets = <FlowBucket>[];
  final counts = <ActivityKind, int>{};
  double incoming = 0, outgoing = 0;
  double get net => incoming - outgoing;
  int get count => counts.values.fold(0, (a, b) => a + b);
}
