import 'package:flutter/material.dart';
import '../../core/utils/formatters.dart';
import 'dashboard_activity.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/desktop_glass.dart';

abstract final class DeskColors {
  static const canvas = AppColors.darkBackground,
      panel = AppColors.darkSurface,
      rail = AppColors.navy,
      line = AppColors.darkBorder,
      muted = AppColors.darkMuted,
      ink = AppColors.lightBackground,
      brand = AppColors.primaryLight,
      income = AppColors.successLight,
      coral = AppColors.dangerLight,
      lilac = AppColors.violet,
      gold = AppColors.accent,
      blue = AppColors.brandBlue;
  static Color kind(ActivityKind kind) => switch (kind) {
        ActivityKind.incoming => income,
        ActivityKind.outgoing => coral,
        ActivityKind.transfer => brand,
        ActivityKind.saving => lilac,
        ActivityKind.commitment => gold,
        ActivityKind.payment => AppColors.primaryLight,
        ActivityKind.other => muted
      };
}

class ActivityIcon extends StatelessWidget {
  const ActivityIcon(this.kind, {super.key});
  final ActivityKind kind;

  @override
  Widget build(BuildContext context) {
    final icon = switch (kind) {
      ActivityKind.incoming => Icons.south_west,
      ActivityKind.outgoing => Icons.north_east,
      ActivityKind.transfer => Icons.swap_horiz,
      ActivityKind.saving => Icons.savings_outlined,
      ActivityKind.commitment => Icons.event_note_outlined,
      ActivityKind.payment => Icons.check_circle_outline,
      ActivityKind.other => Icons.receipt_long_outlined,
    };
    final color = DeskColors.kind(kind);
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(icon, color: color, size: 16),
    );
  }
}

class DeskPanel extends StatelessWidget {
  const DeskPanel({super.key, required this.child, this.padding = 18});
  final Widget child;
  final double padding;
  @override
  Widget build(BuildContext context) =>
      DesktopGlass(padding: EdgeInsets.all(padding), child: child);
}

class AmountCard extends StatelessWidget {
  const AmountCard(this.label, this.amount, this.icon, this.color,
      {super.key, this.footer});
  final String? footer;
  final String label;
  final double amount;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => DeskPanel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: .13),
                  borderRadius: BorderRadius.circular(7)),
              child: Icon(icon, color: color, size: 17)),
          const SizedBox(width: 8),
          Expanded(
              child: Text(label,
                  style:
                      const TextStyle(color: DeskColors.muted, fontSize: 13)))
        ]),
        const SizedBox(height: 12),
        FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(formatAmount(amount),
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()]))),
        if (footer != null) ...[
          const SizedBox(height: 6),
          Text(footer!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: DeskColors.muted, fontSize: 11)),
        ],
      ]));
}

class MetricGrid extends StatelessWidget {
  const MetricGrid(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cols =
            box.maxWidth >= 500 && (children.length <= 3 || box.maxWidth >= 780)
                ? children.length
                : box.maxWidth >= 335
                    ? 2
                    : 1;
        final width = (box.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final child in children) SizedBox(width: width, child: child)
        ]);
      });
}
