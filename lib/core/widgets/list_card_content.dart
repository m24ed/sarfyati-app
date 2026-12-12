import 'desktop_detail_workspace.dart';
import 'package:flutter/material.dart';

/// Consistent list title/date/amount hierarchy; controls never squeeze the title.
class ListCardContent extends StatelessWidget {
  const ListCardContent(
      {super.key,
      required this.title,
      required this.date,
      required this.leading,
      required this.amount,
      this.unitDetails,
      this.actions = const []});
  final String title, date;
  final String? unitDetails;
  final Widget leading, amount;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => isDesktopDashboard
      ? LayoutBuilder(
          builder: (context, box) => box.maxWidth < 580
              ? _stacked(context)
              : Row(children: [
                  leading,
                  const SizedBox(width: 12),
                  Expanded(flex: 3, child: Text(title)),
                  Expanded(flex: 2, child: Text(date)),
                  if (unitDetails != null)
                    Expanded(flex: 2, child: Text(unitDetails!)),
                  Expanded(
                      flex: 2,
                      child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: amount)),
                  ...actions
                ]))
      : _stacked(context);
  Widget _stacked(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Tooltip(
              message: title,
              child: SizedBox(
                height: 48,
                child: LayoutBuilder(
                    builder: (context, constraints) => Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: SizedBox(
                                width: constraints.maxWidth,
                                child: Text(title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            height: 1.3))),
                          ),
                        )),
              ),
            ),
          ),
          ...actions.whereType<PopupMenuButton>(),
        ]),
        const SizedBox(height: 8),
        DefaultTextStyle(
          style: TextStyle(
              color: Theme.of(context).colorScheme.outline,
              fontSize: 12,
              height: 1.5),
          child: unitDetails == null
              ? Text(date)
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(unitDetails!)),
                    const SizedBox(width: 12),
                    Expanded(child: Text(date, textAlign: TextAlign.end)),
                  ],
                ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
              child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FittedBox(fit: BoxFit.scaleDown, child: amount))),
          ...actions.where((action) => action is! PopupMenuButton)
        ]),
      ]);
}
