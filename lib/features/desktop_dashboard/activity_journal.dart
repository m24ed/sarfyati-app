import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../../core/utils/formatters.dart';
import 'dashboard_activity.dart';
import 'dashboard_style.dart';

class ActivityJournal extends StatefulWidget {
  const ActivityJournal(this.entries, {super.key, this.searchFocus});
  final List<ActivityEntry> entries;
  final FocusNode? searchFocus;
  @override
  State<ActivityJournal> createState() => _ActivityJournalState();
}

class _ActivityJournalState extends State<ActivityJournal> {
  String query = '', scope = '';
  ActivityKind? kind;
  DateTimeRange? range;
  bool newest = true;
  int page = 0;
  static const size = 20;
  @override
  Widget build(BuildContext context) {
    final sources = {for (final e in widget.entries) e.scope: e.scopeName};
    final selectedScope = sources.containsKey(scope) ? scope : '';
    final end = range == null
        ? null
        : DateTime(range!.end.year, range!.end.month, range!.end.day + 1);
    final rows = widget.entries
        .where((e) =>
            (kind == null || e.kind == kind) &&
            (selectedScope.isEmpty || e.scope == selectedScope) &&
            (range == null ||
                (!e.date.isBefore(range!.start) && e.date.isBefore(end!))) &&
            '${e.title} ${e.source} ${e.scopeName}'
                .toLowerCase()
                .contains(query.trim().toLowerCase()))
        .toList();
    final ordered = newest ? rows : rows.reversed;
    final last = math.max(0, (rows.length - 1) ~/ size);
    final current = math.min(page, last);
    void filter(VoidCallback update) => setState(() {
          page = 0;
          update();
        });
    return DeskPanel(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
                width: 240,
                child: TextField(
                    focusNode: widget.searchFocus,
                    onChanged: (v) => filter(() => query = v),
                    decoration: const InputDecoration(
                        isDense: true,
                        prefixIcon: Icon(Icons.search),
                        hintText: 'بحث بالعملية أو المصدر'))),
            DropdownButton<ActivityKind?>(
                value: kind,
                hint: const Text('كل الأنواع'),
                items: [
                  const DropdownMenuItem(
                      value: null, child: Text('كل الأنواع')),
                  for (final k in ActivityKind.values)
                    DropdownMenuItem(value: k, child: Text(k.label))
                ],
                onChanged: (v) => filter(() => kind = v)),
            SizedBox(
                width: 155,
                child: DropdownButton<String>(
                    value: selectedScope,
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem(
                          value: '', child: Text('كل المصادر')),
                      for (final s in sources.entries)
                        DropdownMenuItem(
                            value: s.key,
                            child:
                                Text(s.value, overflow: TextOverflow.ellipsis))
                    ],
                    onChanged: (v) => filter(() => scope = v ?? ''))),
            OutlinedButton.icon(
                icon: const Icon(Icons.date_range_outlined, size: 17),
                label: Text(range == null
                    ? 'كل التواريخ'
                    : '${DateFormat('d/M/y').format(range!.start)} – ${DateFormat('d/M/y').format(range!.end)}'),
                onPressed: () async {
                  final dates = [
                    DateTime.now(),
                    if (range != null) ...[range!.start, range!.end],
                    ...widget.entries.map((e) => e.date)
                  ]..sort();
                  final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(dates.first.year),
                      lastDate: DateTime(dates.last.year, 12, 31),
                      initialDateRange: range);
                  if (picked != null && mounted) filter(() => range = picked);
                }),
            if (range != null)
              IconButton(
                  tooltip: 'إلغاء فترة البحث',
                  icon: const Icon(Icons.close),
                  onPressed: () => filter(() => range = null)),
            TextButton.icon(
                onPressed: () => filter(() => newest = !newest),
                icon: const Icon(Icons.swap_vert),
                label: Text(newest ? 'الأحدث أولاً' : 'الأقدم أولاً')),
          ]),
      const SizedBox(height: 18),
      ActivityTable(ordered.skip(current * size).take(size).toList()),
      const Divider(color: DeskColors.line),
      Row(children: [
        Expanded(
            child: Text('${rows.length} عملية',
                style: const TextStyle(color: DeskColors.muted))),
        IconButton(
            tooltip: 'الصفحة السابقة',
            onPressed:
                current == 0 ? null : () => setState(() => page = current - 1),
            icon: const Icon(Icons.chevron_right)),
        Text('${current + 1} / ${last + 1}'),
        IconButton(
            tooltip: 'الصفحة التالية',
            onPressed: current == last
                ? null
                : () => setState(() => page = current + 1),
            icon: const Icon(Icons.chevron_left))
      ]),
    ]));
  }
}

class ActivityTable extends StatelessWidget {
  const ActivityTable(this.rows, {super.key});
  final List<ActivityEntry> rows;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (rows.isEmpty) {
          return const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(
                  child: Text('لا توجد عمليات مطابقة',
                      style: TextStyle(color: DeskColors.muted))));
        }
        final wide = box.maxWidth >= 580;
        Widget cells(
            String title, String source, String kind, String date, String value,
            {ActivityEntry? entry}) {
          final tone =
              entry == null ? DeskColors.muted : DeskColors.kind(entry.kind);
          Widget cell(String s, {Color? color}) => Text(s,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: color));
          return Padding(
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 5),
              child: Row(children: [
                if (wide) ...[
                  entry == null
                      ? const SizedBox(width: 32)
                      : ActivityIcon(entry.kind),
                  const SizedBox(width: 10),
                ],
                Expanded(
                    flex: wide ? 4 : 3,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          cell(title),
                          if (entry != null)
                            cell(wide ? entry.source : '$source • $date',
                                color: DeskColors.muted)
                        ])),
                if (wide)
                  Expanded(
                      flex: 3, child: cell(source, color: DeskColors.muted)),
                if (box.maxWidth >= 390)
                  Expanded(
                      flex: 2,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: entry == null
                            ? cell(kind, color: tone)
                            : Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: tone.withValues(alpha: .10),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: cell(kind, color: tone),
                              ),
                      )),
                if (wide)
                  Expanded(flex: 2, child: cell(date, color: DeskColors.muted)),
                Expanded(
                    flex: 2,
                    child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(value,
                                style: TextStyle(
                                    color: tone,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ]))))),
              ]));
        }

        return Column(children: [
          DecoratedBox(
              decoration: BoxDecoration(
                  color: DeskColors.rail,
                  borderRadius: BorderRadius.circular(6)),
              child: cells('العملية', 'المصدر', 'النوع', 'التاريخ', 'المبلغ')),
          for (final entry in rows)
            Column(children: [
              cells(
                  entry.title,
                  entry.scopeName,
                  entry.kind.label,
                  DateFormat('dd/MM/yy', 'en').format(entry.date.toLocal()),
                  formatAmount(entry.amount),
                  entry: entry),
              const Divider(height: 1, color: DeskColors.line),
            ])
        ]);
      });
}
