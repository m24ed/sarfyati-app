import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Windows chrome and panels share the app's blue and navy palette.
class DesktopGlass extends StatelessWidget {
  const DesktopGlass({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = 20,
    this.frosted = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool frosted;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            AppColors.darkPrimaryTint.withValues(alpha: frosted ? .83 : .78),
            AppColors.darkSurface.withValues(alpha: .97),
            AppColors.navy.withValues(alpha: .94),
          ],
          stops: const [0, .38, 1],
        ),
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: shape,
          border:
              Border.all(color: AppColors.primaryLight.withValues(alpha: .17)),
        ),
        child: Material(
          color: Colors.transparent,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: shape,
      child: frosted
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16), child: surface)
          : surface,
    );
  }
}

/// A consistent canvas behind the frosted toolbars and opaque data.
class DesktopCanvas extends StatelessWidget {
  const DesktopCanvas({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.darkBackground,
          gradient: RadialGradient(
            center: Alignment(.72, -.94),
            radius: 1.3,
            colors: [
              AppColors.headerGlow,
              AppColors.navy,
              AppColors.darkBackground
            ],
            stops: [0, .48, 1],
          ),
        ),
        child: child,
      );
}

class DesktopEmptyPanel extends StatelessWidget {
  const DesktopEmptyPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title, message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => DesktopGlass(
        padding: const EdgeInsets.all(24),
        child: Wrap(
          spacing: 18,
          runSpacing: 14,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                  color: AppColors.darkPrimaryTint,
                  borderRadius: BorderRadius.circular(14)),
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(icon, color: AppColors.primaryLight, size: 26)),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 410),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(message,
                        style: const TextStyle(color: AppColors.darkMuted)),
                  ]),
            ),
            if (action != null) action!,
          ],
        ),
      );
}
