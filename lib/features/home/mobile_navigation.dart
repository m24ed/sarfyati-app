part of 'home_shell.dart';

bool get _mobileNavigation =>
    !kIsWeb &&
    !const bool.fromEnvironment('SARFIYAT_DESKTOP') &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Color _navigationSurface(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkBackground
        : AppColors.darkSurface;

Duration _navigationDuration(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 210);

class HomeNavigationScaffold extends StatelessWidget {
  const HomeNavigationScaffold(
      {super.key, required this.body, required this.bottomNavigationBar});
  final Widget body;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    if (!_mobileNavigation) {
      return Scaffold(
          extendBody: true,
          body: body,
          bottomNavigationBar: bottomNavigationBar);
    }
    final showBar = bottomNavigationBar != null &&
        MediaQuery.viewInsetsOf(context).bottom == 0;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: _navigationSurface(context),
      body: ClipRRect(
        borderRadius:
            BorderRadius.vertical(bottom: Radius.circular(showBar ? 30 : 0)),
        child: dark
            ? AppCanvas(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [.84, 1],
                      colors: [
                        AppColors.darkSurface.withValues(alpha: 0),
                        AppColors.darkSurface.withValues(alpha: .85),
                      ],
                    ),
                  ),
                  child: body,
                ),
              )
            : ColoredBox(color: AppColors.lightBackground, child: body),
      ),
      bottomNavigationBar: showBar ? bottomNavigationBar : null,
    );
  }
}

class _MobileNavigationBar extends StatelessWidget {
  const _MobileNavigationBar({required this.dock});
  final GlassNavigationDock dock;

  @override
  Widget build(BuildContext context) {
    final duration = _navigationDuration(context);
    final height =
        68.0 + (MediaQuery.textScalerOf(context).scale(11) - 11).clamp(0, 24);
    Widget destination(int index) {
      final item = GlassNavigationDock._items[index];
      final selected = dock.selectedIndex == index;
      void activate() => dock.onSelected(index);
      return Expanded(
          child: Semantics(
        key: ValueKey('navigation-tab-$index'),
        label: item.label,
        button: true,
        selected: selected,
        excludeSemantics: true,
        onTap: activate,
        child: InkWell(
          onTap: activate,
          borderRadius: BorderRadius.circular(22),
          child: TweenAnimationBuilder<double>(
            duration: duration,
            curve: Curves.easeOutCubic,
            tween: Tween(end: selected ? 1.0 : 0.0),
            builder: (context, progress, child) {
              final color = Color.lerp(
                  AppColors.darkMuted, AppColors.primaryTint, progress)!;
              return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(item.icon,
                        key: ValueKey('navigation-icon-$index'),
                        size: 24,
                        color: color),
                    const SizedBox(height: 3),
                    Flexible(
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(item.label,
                                    maxLines: 1,
                                    style: TextStyle(
                                        color: color,
                                        fontSize: 11,
                                        height: 1.3,
                                        fontWeight: FontWeight.w600))))),
                    const SizedBox(height: 4),
                    Transform.scale(scale: progress, child: child),
                  ]);
            },
            child: const DecoratedBox(
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primaryLight,
                    boxShadow: [
                      BoxShadow(color: AppColors.brandBlue, blurRadius: 6)
                    ]),
                child: SizedBox.square(dimension: 5)),
          ),
        ),
      ));
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
          systemNavigationBarColor: _navigationSurface(context),
          systemNavigationBarIconBrightness: Brightness.light),
      child: Material(
          key: const ValueKey('navigation-rail'),
          color: _navigationSurface(context),
          child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 4),
              child: SizedBox(
                  height: height,
                  child: Row(
                      textDirection: TextDirection.rtl,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        destination(0),
                        destination(1),
                        Center(child: _QuickAddCapsule(onTap: dock.onAdd)),
                        destination(2),
                        destination(3),
                      ])))),
    );
  }
}

class _QuickAddCapsule extends StatefulWidget {
  const _QuickAddCapsule({required this.onTap});
  final VoidCallback onTap;
  @override
  State<_QuickAddCapsule> createState() => _QuickAddCapsuleState();
}

class _QuickAddCapsuleState extends State<_QuickAddCapsule> {
  bool pressed = false;
  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(24);
    return Semantics(
      key: const ValueKey('tour-add'),
      button: true,
      label: 'إضافة سريعة',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: shape,
        onHighlightChanged: (value) => setState(() => pressed = value),
        child: SizedBox(
            width: 66,
            height: 52,
            child: Center(
                child: AnimatedScale(
              scale:
                  pressed && !MediaQuery.disableAnimationsOf(context) ? .94 : 1,
              duration: _navigationDuration(context),
              curve: Curves.easeOutCubic,
              child: Container(
                  width: 64,
                  height: 42,
                  decoration: BoxDecoration(
                      borderRadius: shape,
                      gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppColors.brandBlue,
                            AppColors.primary,
                            AppColors.primaryDark
                          ]),
                      border: Border.all(
                          color: AppColors.primaryLight.withValues(alpha: .52)),
                      boxShadow: [
                        BoxShadow(
                            color: AppColors.primary.withValues(alpha: .32),
                            blurRadius: 13,
                            offset: const Offset(0, 4))
                      ]),
                  child: Icon(Icons.add_rounded,
                      color: Theme.of(context).colorScheme.onPrimary,
                      size: 28)),
            ))),
      ),
    );
  }
}
