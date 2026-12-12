import 'package:flutter/material.dart';

import '../../core/models/domain_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/desktop_glass.dart';
import '../../core/widgets/desktop_motion.dart';

class DesktopFinancialAccountCard extends StatefulWidget {
  const DesktopFinancialAccountCard({
    super.key,
    required this.account,
    required this.archived,
    required this.amounts,
    required this.onOpen,
    this.menu,
  });

  final FinancialAccount account;
  final bool archived;
  final ({double expenses, double? distributed, double? remaining})? amounts;
  final VoidCallback onOpen;
  final Widget? menu;

  @override
  State<DesktopFinancialAccountCard> createState() =>
      _DesktopFinancialAccountCardState();
}

class _DesktopFinancialAccountCardState
    extends State<DesktopFinancialAccountCard> {
  bool hovered = false;
  bool amountsVisible = true;

  String amount(double? value) => !amountsVisible
      ? '••••••'
      : value == null
          ? '—'
          : formatAmount(value);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final account = widget.account;
    final description = account.description.trim();
    final amounts = widget.amounts;
    final radius = BorderRadius.circular(24);
    return MouseRegion(
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: AnimatedContainer(
        duration: desktopMotionDuration(context, desktopFeedback),
        curve: Curves.easeOutCubic,
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: AppColors.primaryLight.withValues(alpha: hovered ? .55 : 0),
          ),
        ),
        child: DesktopGlass(
          radius: 24,
          child: InkWell(
            onTap: widget.onOpen,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.brandBlue.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                            color:
                                AppColors.primaryLight.withValues(alpha: .20)),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: Icon(Icons.business_outlined,
                            size: 20, color: AppColors.primaryLight),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.archived ? 'مؤرشف' : 'نشط',
                              style: theme.textTheme.labelSmall
                                  ?.copyWith(color: AppColors.primaryLight)),
                          Text(account.name,
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    if (amounts != null)
                      IconButton(
                        tooltip:
                            amountsVisible ? 'إخفاء الأرقام' : 'إظهار الأرقام',
                        onPressed: () =>
                            setState(() => amountsVisible = !amountsVisible),
                        icon: Icon(
                            amountsVisible
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 17),
                      ),
                    if (widget.menu != null) widget.menu!,
                    if (widget.menu == null)
                      AnimatedSlide(
                        duration:
                            desktopMotionDuration(context, desktopFeedback),
                        curve: Curves.easeOutCubic,
                        offset: hovered ? const Offset(-.12, 0) : Offset.zero,
                        child: const Icon(Icons.chevron_left_rounded,
                            size: 19, color: AppColors.darkMuted),
                      ),
                  ]),
                  const SizedBox(height: 10),
                  Text('تاريخ الإنشاء · ${formatDate(account.createdAt)}',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.darkMuted)),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(description, style: theme.textTheme.bodySmall),
                  ],
                  const Divider(height: 22),
                  if (amounts != null)
                    for (final (label, value, color) in [
                      (
                        'مجموع المصاريف',
                        amounts.expenses,
                        AppColors.primaryLight
                      ),
                      (
                        'السلف الموزعة',
                        amounts.distributed,
                        theme.colorScheme.onSurface
                      ),
                      (
                        'المتبقي لدى العملاء',
                        amounts.remaining,
                        (amountsVisible && (amounts.remaining ?? 0) < 0)
                            ? AppColors.dangerLight
                            : theme.colorScheme.onSurface
                      ),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(label,
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: AppColors.darkMuted)),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: Text(amount(value),
                                    textAlign: TextAlign.end,
                                    style: theme.textTheme.labelLarge
                                        ?.copyWith(color: color)),
                              ),
                            ),
                          ],
                        ),
                      )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('منشئ الحساب',
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: AppColors.darkMuted)),
                        Text(
                            account.ownerName.trim().isEmpty
                                ? 'صاحب الحساب'
                                : account.ownerName.trim(),
                            style: theme.textTheme.titleSmall),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
