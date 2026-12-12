import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';

/// A right-hand reveal drawer shared by the persistent home tabs.
class QuickAccessDrawer extends StatefulWidget {
  const QuickAccessDrawer({super.key, required this.child, required this.menu});

  final Widget child;
  final Widget Function(BuildContext context, VoidCallback close) menu;

  static void open(BuildContext context) =>
      context.findAncestorStateOfType<QuickAccessDrawerState>()?.open();

  @override
  State<QuickAccessDrawer> createState() => QuickAccessDrawerState();
}

class QuickAccessDrawerState extends State<QuickAccessDrawer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(vsync: this)
    ..addListener(_changed);
  final _menuFocus = FocusScopeNode(debugLabel: 'Quick access');
  final _pageFocus = FocusScopeNode(debugLabel: 'Home content');
  FocusNode? _previousFocus;
  bool _visible = false;
  double _travel = 1;

  void _changed() {
    final visible = _progress.value > 0;
    if (visible == _visible) return;
    setState(() => _visible = visible);
    if (visible) {
      _previousFocus = FocusManager.instance.primaryFocus;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _visible &&
            (ModalRoute.of(context)?.isCurrent ?? true)) {
          _menuFocus.requestFocus();
        }
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            !_visible &&
            (ModalRoute.of(context)?.isCurrent ?? true)) {
          _previousFocus?.requestFocus();
        }
      });
    }
  }

  void open() {
    HapticFeedback.selectionClick();
    _settle(1);
  }

  void close() => _settle(0);

  void _settle(double target, [double velocity = 0]) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress.value = target;
      return;
    }
    _progress
        .animateWith(SpringSimulation(
      const SpringDescription(mass: 1, stiffness: 420, damping: 41),
      _progress.value,
      target,
      velocity,
      tolerance: const Tolerance(distance: .001, velocity: .001),
    ))
        .then((_) {
      if (mounted) _progress.value = target;
    });
  }

  @override
  void dispose() {
    _progress.dispose();
    _menuFocus.dispose();
    _pageFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_visible,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && _visible) close();
        },
        child: CallbackShortcuts(
          bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
          child: LayoutBuilder(builder: (context, constraints) {
            final menuWidth = math.min(constraints.maxWidth * .80, 360.0);
            _travel = menuWidth;
            final menu = widget.menu(context, close);
            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (_) => _progress.stop(),
              onHorizontalDragUpdate: (details) {
                _progress.value =
                    (_progress.value - details.delta.dx / _travel).clamp(0, 1);
              },
              onHorizontalDragEnd: (details) {
                final velocity = -details.velocity.pixelsPerSecond.dx / _travel;
                final projected = _progress.value + velocity * .18;
                _settle(projected > .5 ? 1 : 0, velocity);
              },
              onHorizontalDragCancel: () =>
                  _settle(_progress.value > .5 ? 1 : 0),
              child: ClipRect(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF0B122A),
                        Color(0xFF070C1B),
                        Color(0xFF03050B)
                      ],
                      stops: [0, .48, 1],
                    ),
                  ),
                  child: AnimatedBuilder(
                    animation: _progress,
                    // Keep the app canvas on the moving surface: home scaffolds are transparent.
                    child: Theme(
                      data: Theme.of(context).copyWith(
                          scaffoldBackgroundColor: AppColors.darkBackground),
                      child: AppCanvas(child: widget.child),
                    ),
                    builder: (context, page) {
                      final p = _progress.value;
                      final reduceMotion =
                          MediaQuery.disableAnimationsOf(context);
                      return Stack(fit: StackFit.expand, children: [
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          width: menuWidth,
                          child: Offstage(
                            offstage: !_visible,
                            child: ExcludeSemantics(
                              excluding: !_visible,
                              child: IgnorePointer(
                                ignoring: !_visible,
                                child: FocusScope(
                                  node: _menuFocus,
                                  canRequestFocus: _visible,
                                  child: Semantics(
                                    scopesRoute: true,
                                    explicitChildNodes: true,
                                    namesRoute: true,
                                    label: 'الوصول السريع',
                                    child: menu,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Transform.translate(
                          offset: Offset(-menuWidth * p, 0),
                          child: Transform.scale(
                            scale: reduceMotion ? 1 : 1 - .12 * p,
                            alignment: Alignment.centerRight,
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(30 * p),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        Colors.black.withValues(alpha: .35 * p),
                                    blurRadius: 32 * p,
                                    offset: Offset(10 * p, 0),
                                  )
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(30 * p),
                                child: Stack(fit: StackFit.expand, children: [
                                  ExcludeSemantics(
                                    excluding: _visible,
                                    child: IgnorePointer(
                                      ignoring: _visible,
                                      child: FocusScope(
                                        node: _pageFocus,
                                        canRequestFocus: !_visible,
                                        child: page!,
                                      ),
                                    ),
                                  ),
                                  if (_visible)
                                    Semantics(
                                      button: true,
                                      label: 'إغلاق الوصول السريع',
                                      child: GestureDetector(
                                        onTap: close,
                                        child: ColoredBox(
                                            color: Colors.black
                                                .withValues(alpha: .12 * p)),
                                      ),
                                    ),
                                ]),
                              ),
                            ),
                          ),
                        ),
                      ]);
                    },
                  ),
                ),
              ),
            );
          }),
        ),
      );
}
