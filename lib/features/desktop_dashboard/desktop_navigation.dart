import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'dashboard_style.dart';
import '../../core/widgets/desktop_glass.dart';
import '../../core/widgets/desktop_motion.dart';

enum DesktopSection {
  overview('نظرة عامة', Icons.dashboard_outlined),
  journal('سجل العمليات', Icons.receipt_long_outlined),
  accounts('الحسابات والصندوق', Icons.account_balance_outlined),
  wallet('المحفظة', Icons.account_balance_wallet_outlined),
  commitments('الديون والأقساط', Icons.event_note_outlined),
  savings('الحصالات المشتركة', Icons.savings_outlined),
  tools('التخطيط والتقارير', Icons.insights_outlined);

  const DesktopSection(this.label, this.icon);
  final String label;
  final IconData icon;
}

class DesktopNavigation extends StatelessWidget {
  const DesktopNavigation({
    super.key,
    required this.section,
    required this.onSelect,
    required this.expanded,
    this.onToggle,
  });

  final DesktopSection section;
  final ValueChanged<DesktopSection> onSelect;
  final bool expanded;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        width: expanded ? 202 : 62,
        duration: desktopMotionDuration(context, desktopNavigation),
        curve: Curves.easeOutCubic,
        child: DesktopGlass(
          radius: 21,
          frosted: true,
          padding: const EdgeInsets.all(7),
          child: Column(children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  for (final destination in DesktopSection.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: _Destination(
                        section: destination,
                        expanded: expanded,
                        selected: destination == section,
                        onPressed: () => onSelect(destination),
                      ),
                    ),
                ],
              ),
            ),
            if (onToggle != null)
              IconButton(
                tooltip:
                    expanded ? 'طي القائمة الجانبية' : 'توسيع القائمة الجانبية',
                onPressed: onToggle,
                icon: AnimatedRotation(
                  turns: expanded ? .5 : 0,
                  duration: desktopMotionDuration(context, desktopNavigation),
                  curve: Curves.easeOutCubic,
                  child: const Icon(Icons.menu_open_rounded, size: 21),
                ),
              ),
          ]),
        ),
      );
}

class _Destination extends StatelessWidget {
  const _Destination(
      {required this.section,
      required this.expanded,
      required this.selected,
      required this.onPressed});
  final DesktopSection section;
  final bool expanded, selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = selected ? DeskColors.brand : DeskColors.muted;
    final shape = BorderRadius.circular(13);
    return Tooltip(
      message: expanded ? '' : section.label,
      child: Semantics(
        label: expanded ? null : section.label,
        selected: selected,
        button: true,
        child: AnimatedContainer(
          duration: desktopMotionDuration(context, desktopFeedback),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            borderRadius: shape,
            gradient: LinearGradient(
              colors: selected
                  ? [
                      AppColors.brandBlue.withValues(alpha: .55),
                      AppColors.primaryDeep.withValues(alpha: .72)
                    ]
                  : [Colors.transparent, Colors.transparent],
            ),
            border: Border.all(
                color: selected
                    ? AppColors.primaryLight.withValues(alpha: .35)
                    : Colors.transparent),
          ),
          child: Material(
              color: Colors.transparent,
              borderRadius: shape,
              child: InkWell(
                borderRadius: shape,
                onTap: onPressed,
                child: SizedBox(
                  height: 46,
                  child: Stack(children: [
                    Positioned.fill(
                        child: LayoutBuilder(builder: (context, box) {
                      final showLabel = expanded && box.maxWidth >= 84;
                      return Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: showLabel ? 12 : 0),
                        child: Row(
                          mainAxisAlignment: showLabel
                              ? MainAxisAlignment.start
                              : MainAxisAlignment.center,
                          children: [
                            Icon(section.icon, size: 21, color: color),
                            if (showLabel) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  section.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: color, fontSize: 13),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    })),
                    if (selected)
                      PositionedDirectional(
                          start: 0,
                          top: 12,
                          bottom: 12,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                                color: AppColors.brandBlue,
                                borderRadius: BorderRadius.circular(3)),
                            child: const SizedBox(width: 3),
                          )),
                  ]),
                ),
              )),
        ),
      ),
    );
  }
}
