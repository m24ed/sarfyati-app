import 'financial_detail.dart';
import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';

const walletCardGradientColors = <Color>[
  AppColors.navy,
  AppColors.navy,
  AppColors.navy,
];
const walletCardAccentColor = AppColors.primaryLight;
const walletCardShadowColor = AppColors.navy;

class FundHeroCard extends StatefulWidget {
  const FundHeroCard({
    super.key,
    required this.total,
    this.onAddAdvance,
    this.onTap,
    this.onTransfer,
    this.receivedTotal,
    this.grantedTotal,
    this.title = 'الصندوق الرئيسي',
    this.valueLabel = 'قيمة الصندوق الحالية',
  });

  final double total;
  final VoidCallback? onTap;
  final VoidCallback? onAddAdvance;
  final VoidCallback? onTransfer;
  final double? receivedTotal;
  final double? grantedTotal;
  final String title;
  final String valueLabel;

  @override
  State<FundHeroCard> createState() => _FundHeroCardState();
}

class _FundHeroCardState extends State<FundHeroCard> {
  bool _visible = true;

  @override
  Widget build(BuildContext context) {
    final showBreakdown =
        widget.receivedTotal != null && widget.grantedTotal != null;
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxHeight < 220;
      final radius = compact ? 20.0 : 28.0;
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: AppColors.primaryLight.withValues(alpha: .20),
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: .18),
              blurRadius: compact ? 18 : 34,
              spreadRadius: compact ? -7 : -10,
              offset: Offset(0, compact ? 8 : 16),
            ),
          ],
        ),
        child: Material(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: Ink(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: AppColors.financeGradient,
                  stops: [0, .48, 1],
                ),
              ),
              child: Stack(children: [
                PositionedDirectional(
                  top: compact ? -74 : -92,
                  end: compact ? -64 : -70,
                  child: Container(
                    width: compact ? 180 : 230,
                    height: compact ? 180 : 230,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.brandBlue.withValues(alpha: .12),
                    ),
                  ),
                ),
                PositionedDirectional(
                  bottom: compact ? -95 : -125,
                  start: compact ? -55 : -75,
                  child: Container(
                    width: compact ? 190 : 250,
                    height: compact ? 190 : 250,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primary.withValues(alpha: .08),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(compact ? 10 : 15),
                  child: Column(children: [
                    SizedBox(
                      height: compact ? 35 : 44,
                      child: Row(children: [
                        Container(
                          width: compact ? 35 : 44,
                          height: compact ? 35 : 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                AppColors.brandBlue,
                                AppColors.primaryDark,
                              ],
                            ),
                            borderRadius:
                                BorderRadius.circular(compact ? 11 : 14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: .18),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: .22),
                                blurRadius: 16,
                              ),
                            ],
                          ),
                          child: Icon(
                            SolarIconsOutline.safe2,
                            color: Colors.white,
                            size: compact ? 21 : 25,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: compact ? 14 : 16,
                                ),
                              ),
                              if (!compact)
                                const Text(
                                  'إدارة السيولة والحركات المالية',
                                  style: TextStyle(
                                    color: Colors.white60,
                                    fontSize: 10.5,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: _visible ? 'إخفاء المبلغ' : 'إظهار المبلغ',
                          padding: EdgeInsets.zero,
                          constraints: BoxConstraints.tightFor(
                            width: compact ? 35 : 40,
                            height: compact ? 35 : 40,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor:
                                Colors.white.withValues(alpha: .08),
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: .10),
                            ),
                          ),
                          onPressed: () => setState(() => _visible = !_visible),
                          icon: Icon(
                            _visible
                                ? SolarIconsOutline.eye
                                : SolarIconsOutline.eyeClosed,
                            color: AppColors.primaryLight,
                            size: compact ? 20 : 22,
                          ),
                        ),
                      ]),
                    ),
                    SizedBox(height: compact ? 5 : 9),
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 11 : 14,
                          vertical: compact ? 2 : 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.navy.withValues(alpha: .48),
                          borderRadius:
                              BorderRadius.circular(compact ? 15 : 20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .08),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              showBreakdown
                                  ? 'الرصيد الحالي'
                                  : widget.valueLabel,
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: compact ? 8.5 : 11.5,
                              ),
                            ),
                            SizedBox(height: compact ? 0 : 2),
                            SizedBox(
                              width: double.infinity,
                              child: FittedBox(
                                alignment: AlignmentDirectional.centerStart,
                                fit: BoxFit.scaleDown,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 180),
                                  child: Text(
                                    _visible
                                        ? formatAmount(widget.total)
                                        : '••••••',
                                    key: ValueKey(_visible),
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: compact ? 17 : 28,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -.4,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (showBreakdown) ...[
                              SizedBox(height: compact ? 2 : 6),
                              Row(children: [
                                Expanded(
                                  child: _FundMetric(
                                    label: 'السلف المستلمة',
                                    value: widget.receivedTotal!,
                                    visible: _visible,
                                    dense: compact,
                                  ),
                                ),
                                _FundMetricDivider(
                                  height: compact ? 24 : 32,
                                ),
                                Expanded(
                                  child: _FundMetric(
                                    label: 'السلف الصادرة',
                                    value: widget.grantedTotal!,
                                    visible: _visible,
                                    dense: compact,
                                  ),
                                ),
                              ]),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (widget.onAddAdvance != null ||
                        widget.onTransfer != null) ...[
                      SizedBox(height: compact ? 5 : 9),
                      SizedBox(
                        height: compact ? 38 : 44,
                        child: Row(children: [
                          Expanded(
                            child: _FundActionButton(
                              label: 'إضافة سلفة',
                              icon: SolarIconsOutline.addCircle,
                              onTap: widget.onAddAdvance,
                              primary: true,
                              compact: compact,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _FundActionButton(
                              label: 'ترحيل',
                              icon: SolarIconsOutline.transferVertical,
                              onTap: widget.onTransfer,
                              compact: compact,
                            ),
                          ),
                        ]),
                      ),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
    });
  }
}

class _FundMetric extends StatelessWidget {
  const _FundMetric({
    required this.label,
    required this.value,
    required this.visible,
    this.dense = false,
  });

  final String label;
  final double value;
  final bool visible;
  final bool dense;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white70,
              fontSize: dense ? 8.5 : 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: dense ? 1 : 4),
          Text(
            visible ? formatAmount(value) : '••••',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: dense ? 10 : 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
}

class _FundMetricDivider extends StatelessWidget {
  const _FundMetricDivider({this.height = 38});

  final double height;

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: height,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: Colors.white12,
      );
}

class _FundActionButton extends StatelessWidget {
  const _FundActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.compact,
    this.primary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool compact;
  final bool primary;

  @override
  Widget build(BuildContext context) => Material(
        color:
            primary ? AppColors.primary : Colors.white.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(compact ? 14 : 17),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(compact ? 14 : 17),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(compact ? 14 : 17),
              border: Border.all(
                color: primary
                    ? AppColors.primaryLight.withValues(alpha: .30)
                    : Colors.white.withValues(alpha: .12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: compact ? 18 : 20),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: compact ? 11 : 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class AccountFinanceSummaryCard extends StatefulWidget {
  const AccountFinanceSummaryCard({
    super.key,
    required this.accountName,
    this.flat = false,
    required this.totalExpenses,
    required this.distributedAdvances,
    this.receivedAdvances,
    required this.listsCount,
    required this.onPreviewPdf,
  });

  final bool flat;
  final String accountName;
  final double totalExpenses;
  final double distributedAdvances;
  final double? receivedAdvances;
  final int listsCount;
  final VoidCallback onPreviewPdf;

  @override
  State<AccountFinanceSummaryCard> createState() =>
      _AccountFinanceSummaryCardState();
}

class ExpenseListHeroCard extends StatelessWidget {
  const ExpenseListHeroCard({
    super.key,
    required this.listName,
    this.flat = false,
    required this.total,
    required this.onPreviewPdf,
    this.privateList = false,
  });

  final bool flat;
  final String listName;
  final double total;
  final VoidCallback onPreviewPdf;
  final bool privateList;

  @override
  Widget build(BuildContext context) => flat
      ? FinancialDetailSummary(
          title: listName,
          subtitle: privateList ? 'المصروف الخاص' : 'قائمة صرفيات',
          label: 'مبلغ إجمالي القائمة',
          amount: formatAmount(total),
          actions: [
              IconButton(
                  tooltip: 'معاينة ملف PDF',
                  onPressed: onPreviewPdf,
                  icon: const Icon(SolarIconsOutline.fileDownload,
                      color: Colors.white70))
            ])
      : ClassyFinanceCardSurface(
          colors: privateList
              ? const [
                  AppColors.navy,
                  AppColors.navy,
                  AppColors.navy,
                ]
              : const [
                  AppColors.navy,
                  AppColors.navy,
                  AppColors.navy,
                ],
          accent: privateList ? AppColors.primaryLight : AppColors.primaryLight,
          shadowColor: privateList ? AppColors.navy : AppColors.navy,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 15, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .13),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Icon(
                        privateList
                            ? SolarIconsOutline.lock
                            : SolarIconsOutline.billList,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            privateList ? 'المصروف الخاص' : 'قائمة صرفيات',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            listName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'معاينة ملف PDF',
                      onPressed: onPreviewPdf,
                      style: IconButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: .14),
                        side: const BorderSide(color: Colors.white24),
                        minimumSize: const Size(42, 42),
                      ),
                      icon:
                          const Icon(SolarIconsOutline.fileDownload, size: 24),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                const Text(
                  'مبلغ إجمالي القائمة',
                  style: TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
                const SizedBox(height: 2),
                Text(
                  formatAmount(total),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.3,
                  ),
                ),
              ],
            ),
          ),
        );
}

class _AccountFinanceSummaryCardState extends State<AccountFinanceSummaryCard> {
  bool _visible = true;

  @override
  Widget build(BuildContext context) => widget.flat
      ? FinancialDetailSummary(
          title: 'ملخص الحساب المالي',
          subtitle: widget.accountName,
          label: 'مجموع الصرفيات',
          amount: _visible ? formatAmount(widget.totalExpenses) : '••••',
          amountColor: widget.receivedAdvances != null &&
                  widget.totalExpenses > widget.receivedAdvances!
              ? AppColors.dangerLight
              : Colors.white,
          actions: [
            IconButton(
                tooltip: 'معاينة تقرير الحساب PDF',
                onPressed: widget.onPreviewPdf,
                icon: const Icon(SolarIconsOutline.fileDownload,
                    color: Colors.white70)),
            IconButton(
                tooltip: _visible ? 'إخفاء الأرقام' : 'إظهار الأرقام',
                onPressed: () => setState(() => _visible = !_visible),
                icon: Icon(
                    _visible
                        ? SolarIconsOutline.eye
                        : SolarIconsOutline.eyeClosed,
                    color: Colors.white70)),
          ],
          metrics: [
            _AccountMetric(
                icon: SolarIconsOutline.transferVertical,
                label: 'السلف الموزعة',
                value: _visible
                    ? formatAmount(widget.distributedAdvances)
                    : '••••'),
            _AccountMetric(
                icon: SolarIconsOutline.documentText,
                label: 'عدد القوائم',
                value: '${widget.listsCount}'),
          ],
        )
      : ClassyFinanceCardSurface(
          colors: widget.receivedAdvances != null &&
                  widget.totalExpenses > widget.receivedAdvances!
              ? const [
                  AppColors.navy,
                  AppColors.navy,
                  AppColors.navy,
                ]
              : const [
                  AppColors.navy,
                  AppColors.navy,
                  AppColors.navy,
                ],
          accent: widget.receivedAdvances != null &&
                  widget.totalExpenses > widget.receivedAdvances!
              ? AppColors.dangerLight
              : AppColors.primaryLight,
          shadowColor: widget.receivedAdvances != null &&
                  widget.totalExpenses > widget.receivedAdvances!
              ? AppColors.navy
              : AppColors.navy,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .13),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Icon(
                        SolarIconsOutline.billList,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ملخص الحساب المالي',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            widget.accountName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'معاينة تقرير الحساب PDF',
                      onPressed: widget.onPreviewPdf,
                      icon: const Icon(
                        SolarIconsOutline.fileDownload,
                        color: Colors.white70,
                        size: 24,
                      ),
                    ),
                    IconButton(
                      tooltip: _visible ? 'إخفاء الأرقام' : 'إظهار الأرقام',
                      onPressed: () => setState(() => _visible = !_visible),
                      icon: Icon(
                        _visible
                            ? SolarIconsOutline.eye
                            : SolarIconsOutline.eyeClosed,
                        color: Colors.white70,
                        size: 24,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 18, color: Colors.white24),
                Row(
                  children: [
                    Expanded(
                      child: _AccountMetric(
                        icon: SolarIconsOutline.billList,
                        label: 'مجموع الصرفيات',
                        value: _visible
                            ? formatAmount(widget.totalExpenses)
                            : '••••',
                      ),
                    ),
                    const _FundMetricDivider(),
                    Expanded(
                      child: _AccountMetric(
                        icon: SolarIconsOutline.transferVertical,
                        label: 'السلف الموزعة',
                        value: _visible
                            ? formatAmount(widget.distributedAdvances)
                            : '••••',
                      ),
                    ),
                    const _FundMetricDivider(),
                    Expanded(
                      child: _AccountMetric(
                        icon: SolarIconsOutline.documentText,
                        label: 'عدد القوائم',
                        value: '${widget.listsCount}',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
}

class _AccountMetric extends StatelessWidget {
  const _AccountMetric(
      {required this.label, required this.value, required this.icon});
  final IconData icon;

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Icon(icon, size: 16, color: AppColors.primaryLight),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      );
}

class ClassyFinanceCardSurface extends StatelessWidget {
  const ClassyFinanceCardSurface({
    super.key,
    required this.colors,
    required this.accent,
    required this.shadowColor,
    required this.child,
    this.onTap,
  });

  final List<Color> colors;
  final Color accent;
  final Color shadowColor;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          boxShadow: [
            BoxShadow(
                color: shadowColor.withValues(alpha: .10),
                blurRadius: 14,
                offset: const Offset(0, 4))
          ],
        ),
        child: Material(
          color: AppColors.navy,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
            side: BorderSide(color: accent.withValues(alpha: .24)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppColors.financeGradient,
                stops: const [0, .45, 1],
              ),
            ),
            child: InkWell(onTap: onTap, child: child),
          ),
        ),
      );
}
