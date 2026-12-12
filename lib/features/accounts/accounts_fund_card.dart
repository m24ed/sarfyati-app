import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';
import '../../core/utils/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/desktop_glass.dart';
import '../treasury/fund_mesh.dart';

class AccountsFundCard extends StatefulWidget {
  const AccountsFundCard(
      {super.key,
      this.compact = false,
      this.desktop = false,
      required this.accountName,
      required this.balance,
      this.expenses,
      this.remaining,
      required this.onOpen});
  final String accountName;
  final double? balance;
  final double? expenses;
  final double? remaining;
  final VoidCallback? onOpen;
  final bool compact, desktop;
  @override
  State<AccountsFundCard> createState() => _AccountsFundCardState();
}

class _AccountsFundCardState extends State<AccountsFundCard> {
  bool _visible = true;
  bool get _deficit => _visible && (widget.remaining ?? 0) < 0;
  Widget amount(double? value, double size) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
          !_visible
              ? '••••••'
              : value == null
                  ? '—'
                  : formatAmount(value),
          maxLines: 1,
          textDirection: (value ?? 0) < 0 ? TextDirection.ltr : null,
          style: TextStyle(
              color: _visible && (value ?? 0) < 0
                  ? AppColors.dangerLight
                  : Colors.white,
              fontSize: size,
              height: 1.25,
              fontWeight: FontWeight.w800)));
  Widget metric(String label, double? value) => Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            height: widget.compact
                ? MediaQuery.textScalerOf(context).scale(16)
                : null,
            width: double.infinity,
            child: FittedBox(
                alignment: AlignmentDirectional.centerStart,
                fit: BoxFit.scaleDown,
                child: Text(label,
                    maxLines: 1,
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 10)))),
        const SizedBox(height: 5),
        SizedBox(
            height: widget.compact
                ? MediaQuery.textScalerOf(context).scale(21)
                : null,
            width: double.infinity,
            child: amount(value, 15)),
      ]));
  @override
  Widget build(BuildContext context) => widget.desktop
      ? _desktopCard()
      : Padding(
          padding: widget.compact
              ? const EdgeInsets.fromLTRB(6, 12, 6, 12)
              : const EdgeInsets.fromLTRB(12, 18, 12, 18),
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
                child: Transform.rotate(
              angle: -.095,
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(32),
                      gradient: LinearGradient(
                          colors: _deficit
                              ? const [Color(0xFFDA5864), Color(0xFF752030)]
                              : const [Color(0xFF78BD95), Color(0xFF286657)]),
                      border: Border.all(color: Colors.white30))),
            )),
            Container(
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: const [
                    BoxShadow(
                        color: Colors.black38,
                        blurRadius: 18,
                        offset: Offset(0, 8))
                  ]),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: _FundSurface(
                      deficit: _deficit,
                      compact: widget.compact,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                            onTap: widget.onOpen,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 12),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      const Icon(SolarIconsOutline.safe2,
                                          color: Colors.white70, size: 23),
                                      const SizedBox(width: 10),
                                      Expanded(
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                            const Text('الصندوق المالي',
                                                style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 14,
                                                    fontWeight:
                                                        FontWeight.w700)),
                                            Text(widget.accountName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    color: Colors.white60,
                                                    fontSize: 10)),
                                          ])),
                                      IconButton(
                                          tooltip: _visible
                                              ? 'إخفاء الرصيد'
                                              : 'إظهار الرصيد',
                                          onPressed: () => setState(
                                              () => _visible = !_visible),
                                          icon: Icon(
                                              _visible
                                                  ? SolarIconsOutline.eye
                                                  : SolarIconsOutline.eyeClosed,
                                              color: Colors.white70,
                                              size: 20)),
                                    ]),
                                    const SizedBox(height: 5),
                                    if (!widget.compact) ...[
                                      const Text('مجموع السلف',
                                          style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 10)),
                                      const SizedBox(height: 4),
                                      SizedBox(
                                          width: double.infinity,
                                          child: amount(widget.balance, 28)),
                                      const SizedBox(height: 12)
                                    ],
                                    Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (widget.compact) ...[
                                            metric(
                                                'مجموع السلف', widget.balance),
                                            const SizedBox(width: 8)
                                          ],
                                          metric(
                                              'مصاريف الحساب', widget.expenses),
                                          if (widget.compact)
                                            const SizedBox(width: 8)
                                          else
                                            Container(
                                                height: 32,
                                                width: 1,
                                                color: Colors.white24,
                                                margin:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 14)),
                                          metric('المتبقي في الصندوق',
                                              widget.remaining),
                                        ]),
                                  ]),
                            )),
                      ))),
            ),
          ]),
        );

  Widget _desktopCard() => DesktopGlass(
        radius: 24,
        child: Material(
            color: _deficit ? const Color(0xFF671D2A) : Colors.transparent,
            child: InkWell(
              onTap: widget.onOpen,
              borderRadius: BorderRadius.circular(24),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const Icon(SolarIconsOutline.safe2,
                          color: AppColors.primaryLight, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text('الصندوق المالي',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: _visible ? 'إخفاء الرصيد' : 'إظهار الرصيد',
                        onPressed: () => setState(() => _visible = !_visible),
                        icon: Icon(
                          _visible
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppColors.primaryLight,
                          size: 17,
                        ),
                      ),
                    ]),
                    Text(widget.accountName,
                        style: const TextStyle(color: AppColors.darkMuted)),
                    const Divider(height: 20),
                    LayoutBuilder(builder: (context, box) {
                      final metrics = [
                        ('مجموع السلف', widget.balance),
                        ('مصاريف الحساب', widget.expenses),
                        ('المتبقي في الصندوق', widget.remaining),
                      ];
                      if (box.maxWidth >= 450) {
                        return Row(children: [
                          for (final (label, value) in metrics)
                            metric(label, value),
                        ]);
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (label, value) in metrics)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(children: [
                                Expanded(
                                    child: Text(label,
                                        style: const TextStyle(
                                            color: AppColors.darkMuted,
                                            fontSize: 11))),
                                const SizedBox(width: 6),
                                Flexible(
                                    child: Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: amount(value, 14),
                                )),
                              ]),
                            )
                        ],
                      );
                    }),
                    if (widget.onOpen != null)
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text('فتح الصندوق  ‹',
                            style: TextStyle(
                                color: AppColors.primaryLight, fontSize: 12)),
                      ),
                  ],
                ),
              ),
            )),
      );
}

class _FundSurface extends StatelessWidget {
  const _FundSurface(
      {required this.compact, required this.deficit, required this.child});
  final bool deficit;
  final bool compact;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (deficit) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: const Color(0x66FFACAC)),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF9B3043), Color(0xFF651C29), Color(0xFF451222)],
          ),
        ),
        child: child,
      );
    }
    if (!compact) return FundMesh(treasury: true, child: child);
    return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: DecoratedBox(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: const Color(0x55CEFDE5)),
                gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xD221876A),
                      Color(0xDC144A40),
                      Color(0xCC266350)
                    ])),
            child: child));
  }
}
