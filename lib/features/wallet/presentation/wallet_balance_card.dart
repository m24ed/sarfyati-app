part of '../wallet_page.dart';

class WalletBalanceCard extends StatefulWidget {
  const WalletBalanceCard({
    super.key,
    required this.balance,
    required this.expensesTotal,
    required this.onPreviewPdf,
    this.onOpenExpenses,
  });
  final double balance;
  final double expensesTotal;
  final VoidCallback onPreviewPdf;
  final VoidCallback? onOpenExpenses;

  @override
  State<WalletBalanceCard> createState() => _WalletBalanceCardState();
}

class _WalletBalanceCardState extends State<WalletBalanceCard> {
  bool _showBalance = true;

  @override
  Widget build(BuildContext context) => isDesktopDashboard
      ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('الرصيد المتاح'),
          Text(_showBalance ? formatAmount(widget.balance) : '••••••',
              style: Theme.of(context).textTheme.headlineSmall),
          Text('مشتريات القوائم  ${formatAmount(widget.expensesTotal)}'),
          Wrap(children: [
            IconButton(
                tooltip: 'إظهار أو إخفاء الرصيد',
                onPressed: () => setState(() => _showBalance = !_showBalance),
                icon: const Icon(Icons.visibility_outlined)),
            IconButton(
                tooltip: 'تقرير PDF',
                onPressed: widget.onPreviewPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined)),
            IconButton(
                tooltip: 'المشتريات',
                onPressed: widget.onOpenExpenses,
                icon: const Icon(Icons.shopping_bag_outlined))
          ])
        ])
      : SizedBox(
          height: 238,
          child: _WalletPocketFrame(
            header: Padding(
              padding: const EdgeInsets.fromLTRB(16, 11, 16, 34),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .20),
                      ),
                    ),
                    child: const Icon(
                      SolarIconsOutline.wallet,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'المحفظة الشخصية',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'إدارة الرصيد والمشتريات',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            body: Padding(
              padding: const EdgeInsets.fromLTRB(18, 30, 18, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _WalletPocketAmounts(
                      balance: widget.balance,
                      expensesTotal: widget.expensesTotal,
                      showBalance: _showBalance),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: _WalletCardButton(
                          label: 'المشتريات',
                          icon: SolarIconsOutline.cart,
                          onTap: widget.onOpenExpenses,
                          highlighted: true,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Tooltip(
                          message: 'تصدير PDF',
                          child: _WalletCardButton(
                            label: 'تقرير PDF',
                            icon: SolarIconsOutline.documentText,
                            onTap: widget.onPreviewPdf,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _WalletCardButton(
                          label: _showBalance ? 'إخفاء' : 'إظهار',
                          icon: _showBalance
                              ? SolarIconsOutline.eyeClosed
                              : SolarIconsOutline.eye,
                          onTap: () => setState(
                            () => _showBalance = !_showBalance,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
}

class _WalletPocketFrame extends StatelessWidget {
  const _WalletPocketFrame(
      {super.key,
      required this.header,
      required this.body,
      this.compact = false});
  final Widget header;
  final Widget body;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final foldOffset = compact
        ? 32.0 +
            (MediaQuery.textScalerOf(context).scale(14) - 14)
                    .clamp(0, double.infinity) *
                2
        : 48.0;
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        PositionedDirectional(
          top: foldOffset - 14,
          start: 0,
          end: 0,
          bottom: 0,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.primaryDeep,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: AppColors.primaryLight.withValues(alpha: .16),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: .16),
                  blurRadius: 30,
                  spreadRadius: -10,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
          ),
        ),
        PositionedDirectional(
          top: 0,
          start: 12,
          end: 12,
          height: foldOffset + 56,
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  AppColors.brandBlue,
                  AppColors.primary,
                  AppColors.primaryDark,
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Colors.white.withValues(alpha: .16),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: .18),
                  blurRadius: 28,
                  spreadRadius: -8,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: header,
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: foldOffset),
          child: ClipPath(
            clipper: const _WalletPocketClipper(),
            child: CustomPaint(
              foregroundPainter: const _WalletPocketSeamPainter(),
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      AppColors.primaryDark,
                      AppColors.headerGlow,
                      AppColors.navy,
                    ],
                    stops: [0, .46, 1],
                  ),
                ),
                child: Stack(children: [
                  PositionedDirectional(
                    top: -76,
                    end: -52,
                    child: Container(
                      width: 220,
                      height: 220,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.brandBlue.withValues(alpha: .14),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    bottom: -105,
                    start: -64,
                    child: Container(
                      width: 230,
                      height: 230,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.brandBlue.withValues(alpha: .12),
                      ),
                    ),
                  ),
                  body,
                ]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WalletPocketAmounts extends StatelessWidget {
  const _WalletPocketAmounts(
      {required this.balance,
      required this.expensesTotal,
      required this.showBalance,
      this.compact = false});
  final double? balance, expensesTotal;
  final bool showBalance, compact;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text(
          'الرصيد المتاح',
          style: TextStyle(
            color: AppColors.primaryLight,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 1),
        SizedBox(
          width: double.infinity,
          child: FittedBox(
            alignment: AlignmentDirectional.centerStart,
            fit: BoxFit.scaleDown,
            child: Text(
              showBalance
                  ? (balance == null ? '—' : formatAmount(balance!))
                  : '••••••',
              key: const ValueKey('wallet-balance-amount'),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: (balance ?? 0) < 0
                        ? AppColors.dangerLight
                        : Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.5,
                  ),
            ),
          ),
        ),
        SizedBox(height: compact ? 0 : 4),
        Container(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: compact ? 1 : 4,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: Colors.white.withValues(alpha: .10),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    SolarIconsOutline.billList,
                    size: 16,
                    color: AppColors.dangerLight,
                  ),
                  const SizedBox(width: 7),
                  const Text(
                    'صرفيات القوائم',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    expensesTotal == null ? '—' : formatAmount(expensesTotal!),
                    style: const TextStyle(
                      color: AppColors.dangerLight,
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            )),
      ]);
}

class _WalletPocketClipper extends CustomClipper<Path> {
  const _WalletPocketClipper();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 10)
    ..cubicTo(size.width * .20, 0, size.width * .38, 5, size.width * .56, 21)
    ..cubicTo(size.width * .72, 36, size.width * .87, 33, size.width, 20)
    ..lineTo(size.width, size.height - 28)
    ..quadraticBezierTo(size.width, size.height, size.width - 28, size.height)
    ..lineTo(28, size.height)
    ..quadraticBezierTo(0, size.height, 0, size.height - 28)
    ..close();

  @override
  bool shouldReclip(_WalletPocketClipper oldClipper) => false;
}

class _WalletPocketSeamPainter extends CustomPainter {
  const _WalletPocketSeamPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final seam = Path()
      ..moveTo(2, 13)
      ..cubicTo(size.width * .20, 3, size.width * .38, 8, size.width * .56, 24)
      ..cubicTo(size.width * .72, 39, size.width * .87, 36, size.width - 2, 23);
    canvas.drawPath(
      seam,
      Paint()
        ..color = AppColors.primaryLight.withValues(alpha: .34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_WalletPocketSeamPainter oldDelegate) => false;
}

class _WalletCardButton extends StatelessWidget {
  const _WalletCardButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.highlighted = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: highlighted
                        ? const [Color(0xBA7193FF), Color(0x663E53D2)]
                        : const [Color(0x40FFFFFF), Color(0x0FFFFFFF)],
                  ),
                  border: Border.all(
                    color: highlighted
                        ? AppColors.primaryLight.withValues(alpha: .42)
                        : Colors.white.withValues(alpha: .24),
                  ),
                  boxShadow: highlighted
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: .18),
                            blurRadius: 14,
                          ),
                        ]
                      : null,
                ),
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const SizedBox(height: 4),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  )),
            ],
          ),
        ),
      );
}
