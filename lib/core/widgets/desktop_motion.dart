import 'package:flutter/material.dart';
import 'package:get/get.dart';

const desktopFeedback = Duration(milliseconds: 140);
const desktopNavigation = Duration(milliseconds: 210);

Duration desktopMotionDuration(BuildContext context, Duration duration) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

/// Key the entrance by navigation destination so stream updates stay steady.
class DesktopSectionEntrance extends StatelessWidget {
  const DesktopSectionEntrance({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = desktopMotionDuration(context, desktopNavigation);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, value, child) {
        final progress = duration == Duration.zero ? 1.0 : value;
        return Opacity(
          opacity: .6 + .4 * progress,
          child: Transform.translate(
            offset: Offset(0, 7 * (1 - progress)),
            child: child,
          ),
        );
      },
    );
  }
}

class DesktopPageTransition extends CustomTransition {
  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;

    final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: eased,
      child: SlideTransition(
        position:
            eased.drive(Tween(begin: const Offset(0, .012), end: Offset.zero)),
        child: child,
      ),
    );
  }
}
