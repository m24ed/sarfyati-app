part of '../wallet_page.dart';

class _WalletBackdrop extends StatelessWidget {
  const _WalletBackdrop({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget glow(Alignment center, Color color) => DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: center,
              radius: .85,
              colors: [
                color.withValues(alpha: dark ? .22 : .11),
                color.withValues(alpha: 0),
              ],
            ),
          ),
        );
    return Stack(
      fit: StackFit.expand,
      children: [
        glow(const Alignment(.95, -.45), AppColors.brandBlue),
        glow(const Alignment(-1, .04), AppColors.violet),
        BackdropGroup(child: child),
      ],
    );
  }
}

class _WalletGlass extends StatelessWidget {
  const _WalletGlass({
    required this.child,
    this.tint,
    this.onTap,
  });

  final Widget child;
  final Color? tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(21);
    final highlight = tint ?? Colors.white;
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter.grouped(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
                color: dark
                    ? Colors.white.withValues(alpha: .18)
                    : AppColors.primary.withValues(alpha: .16)),
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: dark
                  ? [
                      highlight.withValues(alpha: tint == null ? .12 : .24),
                      Colors.white.withValues(alpha: .055),
                      highlight.withValues(alpha: .10),
                    ]
                  : [
                      Colors.white,
                      Colors.white70,
                      highlight.withValues(alpha: .14)
                    ],
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(onTap: onTap, child: child),
          ),
        ),
      ),
    );
  }
}
