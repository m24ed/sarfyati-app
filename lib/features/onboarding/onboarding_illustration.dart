import 'package:flutter/material.dart';

enum OnboardingScene { accounts, privacy, wallet }

class OnboardingIllustration extends StatelessWidget {
  const OnboardingIllustration({super.key, required this.scene});

  final OnboardingScene scene;

  String get _label => switch (scene) {
        OnboardingScene.accounts => 'رسم توضيحي لتنظيم الحسابات والقوائم',
        OnboardingScene.privacy => 'رسم توضيحي لخصوصية العملاء',
        OnboardingScene.wallet => 'رسم توضيحي للمحفظة والصندوق',
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      image: true,
      label: _label,
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutBack,
        tween: Tween(begin: .88, end: 1),
        builder: (context, value, child) => Opacity(
          opacity: value.clamp(0, 1),
          child: Transform.scale(scale: value, child: child),
        ),
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _OnboardingPainter(scene, colors),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _OnboardingPainter extends CustomPainter {
  const _OnboardingPainter(this.scene, this.colors);

  final OnboardingScene scene;
  final ColorScheme colors;

  Color get primary => colors.primary;
  Color get accent => colors.tertiary;
  Color get ink => colors.onSurface;
  Color get surface => colors.surface;
  Color get muted => colors.onSurfaceVariant;

  Paint fill(Color color) => Paint()..color = color;
  Paint stroke(Color color, [double width = 3]) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  RRect rounded(Rect rect, [double radius = 18]) =>
      RRect.fromRectAndRadius(rect, Radius.circular(radius));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 320, size.height / 220);
    canvas.drawCircle(
        const Offset(46, 34), 42, fill(primary.withValues(alpha: .08)));
    canvas.drawCircle(
        const Offset(280, 186), 54, fill(accent.withValues(alpha: .08)));
    switch (scene) {
      case OnboardingScene.accounts:
        _accounts(canvas);
      case OnboardingScene.privacy:
        _privacy(canvas);
      case OnboardingScene.wallet:
        _wallet(canvas);
    }
    canvas.restore();
  }

  void _accounts(Canvas canvas) {
    canvas.drawRRect(rounded(const Rect.fromLTWH(54, 22, 212, 176), 26),
        fill(colors.surfaceContainerHighest));
    canvas.drawRRect(rounded(const Rect.fromLTWH(54, 22, 212, 176), 26),
        stroke(primary.withValues(alpha: .24), 2));

    canvas.drawRRect(rounded(const Rect.fromLTWH(74, 43, 108, 35), 11),
        fill(primary.withValues(alpha: .16)));
    canvas.drawCircle(const Offset(93, 60), 8, fill(primary));
    canvas.drawRRect(rounded(const Rect.fromLTWH(109, 52, 55, 5), 3),
        fill(ink.withValues(alpha: .72)));
    canvas.drawRRect(rounded(const Rect.fromLTWH(109, 63, 38, 4), 2),
        fill(muted.withValues(alpha: .42)));

    for (var index = 0; index < 3; index++) {
      final top = 91.0 + (index * 25);
      canvas.drawRRect(rounded(Rect.fromLTWH(74, top, 105, 17), 6),
          fill(surface.withValues(alpha: .82)));
      canvas.drawCircle(
          Offset(88, top + 8.5), 4, fill(index == 1 ? accent : primary));
      canvas.drawRRect(rounded(Rect.fromLTWH(98, top + 6, 54, 4), 2),
          fill(muted.withValues(alpha: .48)));
    }

    canvas.drawRRect(rounded(const Rect.fromLTWH(194, 44, 52, 121), 14),
        fill(surface.withValues(alpha: .9)));
    final bars = <double>[25, 47, 34];
    for (var index = 0; index < bars.length; index++) {
      final height = bars[index];
      canvas.drawRRect(
          rounded(Rect.fromLTWH(205 + index * 11, 145 - height, 7, height), 4),
          fill(index == 1 ? accent : primary.withValues(alpha: .72)));
    }
    canvas.drawLine(const Offset(204, 146), const Offset(237, 146),
        stroke(muted.withValues(alpha: .32), 2));

    canvas.drawCircle(const Offset(47, 164), 20, fill(primary));
    final check = Path()
      ..moveTo(37, 164)
      ..lineTo(44, 171)
      ..lineTo(57, 156);
    canvas.drawPath(check, stroke(colors.onPrimary, 4));
    _spark(canvas, const Offset(272, 44), accent);
  }

  void _privacy(Canvas canvas) {
    const center = Offset(160, 105);
    final connection = stroke(primary.withValues(alpha: .24), 3);
    for (final point in const [
      Offset(66, 57),
      Offset(255, 57),
      Offset(62, 168),
      Offset(258, 168),
    ]) {
      canvas.drawLine(center, point, connection);
    }

    _person(canvas, const Offset(66, 57), primary, small: true);
    _person(canvas, const Offset(255, 57), accent, small: true);
    _person(canvas, const Offset(62, 168), accent, small: true);
    _person(canvas, const Offset(258, 168), primary, small: true);

    final shield = Path()
      ..moveTo(160, 31)
      ..cubicTo(181, 43, 204, 47, 211, 49)
      ..lineTo(211, 104)
      ..cubicTo(211, 140, 189, 166, 160, 181)
      ..cubicTo(131, 166, 109, 140, 109, 104)
      ..lineTo(109, 49)
      ..cubicTo(131, 47, 144, 40, 160, 31)
      ..close();
    canvas.drawPath(shield, fill(colors.surfaceContainerHighest));
    canvas.drawPath(shield, stroke(primary, 4));
    _person(canvas, const Offset(160, 93), primary);

    canvas.drawRRect(
        rounded(const Rect.fromLTWH(137, 124, 46, 34), 10), fill(primary));
    canvas.drawArc(const Rect.fromLTWH(147, 108, 26, 29), 3.15, 3.0, false,
        stroke(primary, 5));
    canvas.drawCircle(const Offset(160, 140), 4, fill(colors.onPrimary));
    canvas.drawRRect(rounded(const Rect.fromLTWH(158, 141, 4, 8), 2),
        fill(colors.onPrimary));
    _spark(canvas, const Offset(95, 33), accent);
  }

  void _wallet(Canvas canvas) {
    canvas.drawRRect(rounded(const Rect.fromLTWH(28, 65, 130, 100), 24),
        fill(primary.withValues(alpha: .18)));
    canvas.drawRRect(
        rounded(const Rect.fromLTWH(39, 78, 119, 84), 20), fill(primary));
    canvas.drawRRect(rounded(const Rect.fromLTWH(105, 101, 67, 36), 12),
        fill(colors.surfaceContainerHighest));
    canvas.drawCircle(const Offset(129, 119), 5, fill(accent));

    canvas.drawRRect(rounded(const Rect.fromLTWH(206, 47, 86, 126), 20),
        fill(colors.surfaceContainerHighest));
    canvas.drawRRect(rounded(const Rect.fromLTWH(206, 47, 86, 126), 20),
        stroke(primary.withValues(alpha: .55), 3));
    canvas.drawRRect(rounded(const Rect.fromLTWH(224, 64, 50, 18), 7),
        fill(primary.withValues(alpha: .17)));
    canvas.drawCircle(
        const Offset(249, 117), 23, stroke(primary.withValues(alpha: .85), 5));
    canvas.drawCircle(const Offset(249, 117), 5, fill(primary));
    canvas.drawLine(
        const Offset(249, 117), const Offset(259, 106), stroke(primary, 3));
    canvas.drawRRect(rounded(const Rect.fromLTWH(229, 153, 40, 5), 3),
        fill(muted.withValues(alpha: .38)));

    final arrow = Path()
      ..moveTo(154, 79)
      ..cubicTo(172, 59, 190, 62, 202, 78)
      ..moveTo(194, 69)
      ..lineTo(203, 78)
      ..lineTo(191, 82);
    canvas.drawPath(arrow, stroke(accent, 4));

    for (var index = 0; index < 3; index++) {
      canvas.drawOval(Rect.fromLTWH(157 + index * 9, 151 - index * 8, 28, 10),
          fill(accent.withValues(alpha: .92)));
      canvas.drawOval(Rect.fromLTWH(157 + index * 9, 147 - index * 8, 28, 10),
          stroke(colors.onTertiary.withValues(alpha: .7), 1.5));
    }
    _receipt(canvas);
    _spark(canvas, const Offset(285, 32), primary);
  }

  void _receipt(Canvas canvas) {
    final receipt = Path()
      ..moveTo(130, 19)
      ..lineTo(183, 19)
      ..lineTo(183, 59)
      ..lineTo(177, 54)
      ..lineTo(171, 59)
      ..lineTo(165, 54)
      ..lineTo(159, 59)
      ..lineTo(153, 54)
      ..lineTo(147, 59)
      ..lineTo(141, 54)
      ..lineTo(135, 59)
      ..lineTo(130, 55)
      ..close();
    canvas.drawPath(receipt, fill(surface));
    canvas.drawPath(receipt, stroke(primary.withValues(alpha: .35), 2));
    canvas.drawRRect(rounded(const Rect.fromLTWH(141, 31, 31, 4), 2),
        fill(muted.withValues(alpha: .45)));
    canvas.drawRRect(rounded(const Rect.fromLTWH(141, 41, 22, 4), 2),
        fill(primary.withValues(alpha: .7)));
  }

  void _person(Canvas canvas, Offset center, Color color,
      {bool small = false}) {
    final scale = small ? .72 : 1.0;
    canvas.drawCircle(center, 27 * scale, fill(surface));
    canvas.drawCircle(
        center, 27 * scale, stroke(color.withValues(alpha: .5), 2.5));
    canvas.drawCircle(center.translate(0, -6 * scale), 8 * scale, fill(color));
    canvas.drawRRect(
        rounded(
            Rect.fromCenter(
                center: center.translate(0, 11 * scale),
                width: 27 * scale,
                height: 14 * scale),
            8 * scale),
        fill(color.withValues(alpha: .72)));
  }

  void _spark(Canvas canvas, Offset center, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - 12)
      ..lineTo(center.dx + 4, center.dy - 4)
      ..lineTo(center.dx + 12, center.dy)
      ..lineTo(center.dx + 4, center.dy + 4)
      ..lineTo(center.dx, center.dy + 12)
      ..lineTo(center.dx - 4, center.dy + 4)
      ..lineTo(center.dx - 12, center.dy)
      ..lineTo(center.dx - 4, center.dy - 4)
      ..close();
    canvas.drawPath(path, fill(color));
  }

  @override
  bool shouldRepaint(covariant _OnboardingPainter oldDelegate) =>
      oldDelegate.scene != scene || oldDelegate.colors != colors;
}
