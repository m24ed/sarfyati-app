import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum FinancialDetailTone { standard, account, list, sublist }

/// Shared full-page backdrop for financial detail screens.
class FinancialDetailScaffold extends StatelessWidget {
  const FinancialDetailScaffold(
      {super.key,
      this.appBar,
      required this.body,
      this.bottomNavigationBar,
      this.tone = FinancialDetailTone.standard});
  final FinancialDetailTone tone;
  final PreferredSizeWidget? appBar;

  List<Color> get _colors => switch (tone) {
        FinancialDetailTone.standard => const [
            AppColors.primary,
            AppColors.headerGlow,
            AppColors.darkBackground,
            AppColors.darkBackground
          ],
        FinancialDetailTone.account => const [
            Color(0xFF343D70),
            Color(0xFF191F3C),
            AppColors.darkBackground,
            AppColors.darkBackground
          ],
        FinancialDetailTone.list => const [
            Color(0xFF514064),
            Color(0xFF262033),
            AppColors.darkBackground,
            AppColors.darkBackground
          ],
        FinancialDetailTone.sublist => const [
            Color(0xFF2B505A),
            Color(0xFF152A34),
            AppColors.darkBackground,
            AppColors.darkBackground
          ],
      };
  final Widget body;
  final Widget? bottomNavigationBar;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: _colors,
                stops: [0, .16, .38, 1])),
        child: Theme(
            data: Theme.of(context).copyWith(
                appBarTheme: Theme.of(context).appBarTheme.copyWith(
                    backgroundColor: Colors.transparent,
                    surfaceTintColor: Colors.transparent)),
            child: Scaffold(
                backgroundColor: Colors.transparent,
                appBar: appBar,
                body: body,
                bottomNavigationBar: bottomNavigationBar)),
      );
}

/// Unboxed summary with a centered amount and accessible header actions.
class FinancialDetailSummary extends StatelessWidget {
  const FinancialDetailSummary(
      {super.key,
      required this.title,
      required this.label,
      required this.amount,
      this.subtitle,
      this.actions = const [],
      this.metrics = const [],
      this.amountColor = Colors.white});
  final String title, label, amount;
  final String? subtitle;
  final List<Widget> actions, metrics;
  final Color amountColor;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
                child: Text(title,
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 14))),
            ...actions,
          ]),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, fontSize: 11))
          ],
          const SizedBox(height: 14),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 8),
          FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(amount,
                  style: TextStyle(
                      color: amountColor,
                      fontSize: 34,
                      height: 1.25,
                      fontWeight: FontWeight.w800))),
          if (metrics.isNotEmpty) ...[
            const SizedBox(height: 22),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < metrics.length; i++) ...[
                if (i > 0)
                  Container(
                      width: 1,
                      height: 36,
                      color: Colors.white24,
                      margin: const EdgeInsets.symmetric(horizontal: 12)),
                Expanded(child: metrics[i]),
              ],
            ])
          ],
          const SizedBox(height: 12),
        ]),
      );
}
