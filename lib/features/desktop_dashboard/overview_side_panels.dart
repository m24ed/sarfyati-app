import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import 'dashboard_activity.dart';
import 'dashboard_style.dart';

class OverviewBalances extends StatelessWidget {
  const OverviewBalances(this.data, {super.key, this.onWallet, this.onDeposit});
  final DashboardSnapshot data;
  final VoidCallback? onWallet, onDeposit;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: const BoxDecoration(
                gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [
                AppColors.primaryDark,
                AppColors.primaryDeep,
                AppColors.navy
              ],
              stops: [0, .64, 1],
            )),
            child: CustomPaint(painter: _WalletContours()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Icon(Icons.account_balance_wallet_outlined,
                  color: Colors.white, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                  child: Text('المحفظة الشخصية',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600))),
              if (onWallet != null)
                IconButton(
                    tooltip: 'فتح المحفظة',
                    onPressed: onWallet,
                    color: Colors.white,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.arrow_forward, size: 18)),
            ]),
            const SizedBox(height: 12),
            const Text('الرصيد المتاح',
                style: TextStyle(color: AppColors.primaryTint, fontSize: 12)),
            const SizedBox(height: 2),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(formatAmount(data.walletBalance),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 31,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()])),
              ),
            ),
            if (onDeposit != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _DepositButton(onPressed: onDeposit!),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _WalletContours extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()
      ..color = AppColors.primaryLight.withValues(alpha: .16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var radius = 46.0; radius <= 126; radius += 13) {
      canvas.drawOval(
          Rect.fromCenter(
            center: Offset(size.width * .14, size.height * .9),
            width: radius * 2.8,
            height: radius * 1.36,
          ),
          brush);
    }
  }

  @override
  bool shouldRepaint(covariant _WalletContours oldDelegate) => false;
}

class _DepositButton extends StatelessWidget {
  const _DepositButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryTint,
          foregroundColor: AppColors.navy,
          visualDensity: VisualDensity.compact,
        ),
        onPressed: onPressed,
        icon: const Icon(Icons.add_rounded, size: 17),
        label: const Text('إيداع'),
      );
}

class OverviewCommitments extends StatelessWidget {
  const OverviewCommitments(this.data, {super.key});
  final DashboardSnapshot data;

  @override
  Widget build(BuildContext context) {
    final metrics = [
      ('ديون متبقية عليّ', data.owed, Icons.call_made, DeskColors.coral),
      (
        'ديون متبقية لي',
        data.receivable,
        Icons.call_received,
        DeskColors.income
      ),
      (
        'أقساط متبقية',
        data.installments,
        Icons.calendar_today_outlined,
        DeskColors.gold
      ),
      (
        'مساهمات الحصالات المشتركة',
        data.savings,
        Icons.savings_outlined,
        DeskColors.lilac
      ),
    ];
    return DeskPanel(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('الالتزامات والادخار',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      const SizedBox(height: 5),
      for (final (label, amount, icon, color) in metrics)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
            const SizedBox(width: 6),
            Flexible(
                child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(formatAmount(amount),
                            style: const TextStyle(
                                fontWeight: FontWeight.w600))))),
          ]),
        ),
    ]));
  }
}

class RecentActivityPanel extends StatelessWidget {
  const RecentActivityPanel(this.entries, {super.key, required this.onJournal});
  final List<ActivityEntry> entries;
  final VoidCallback onJournal;

  @override
  Widget build(BuildContext context) {
    final dates = DateFormat('d MMM', 'ar');
    return DeskPanel(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Expanded(
            child: Text('أحدث العمليات',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17))),
        IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'السجل الكامل',
            onPressed: onJournal,
            icon: const Icon(Icons.arrow_forward, size: 18)),
      ]),
      if (entries.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Text('لا توجد عمليات بعد',
              style: TextStyle(color: DeskColors.muted)),
        ),
      for (final e in entries.take(6))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            ActivityIcon(e.kind),
            const SizedBox(width: 8),
            Expanded(
                flex: 3,
                child: Tooltip(
                    message: e.title,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 13)),
                          Text(
                              '${e.scopeName} · ${dates.format(e.date.toLocal())}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: DeskColors.muted, fontSize: 11)),
                        ]))),
            const SizedBox(width: 8),
            Flexible(
                flex: 2,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(formatAmount(e.amount),
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: DeskColors.kind(e.kind)))),
                )),
          ]),
        ),
    ]));
  }
}
