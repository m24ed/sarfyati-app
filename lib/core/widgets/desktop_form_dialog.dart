import 'package:flutter/material.dart';

import 'desktop_glass.dart';
import 'desktop_motion.dart';

Future<T?> showDesktopFormDialog<T>(
  BuildContext context,
  WidgetBuilder builder, {
  required bool dismissible,
}) async {
  final navigator = Navigator.of(context);
  final route = DialogRoute<T>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .62),
    barrierDismissible: dismissible,
    animationStyle: AnimationStyle(
      duration: desktopMotionDuration(context, desktopNavigation),
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ),
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 680),
      child: DesktopGlass(
        key: const ValueKey('desktop-form-dialog'),
        radius: 24,
        frosted: true,
        child: Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Builder(builder: builder)),
      ),
    ),
  );
  final result = await navigator.push(route);
  await route.completed;
  return result;
}
