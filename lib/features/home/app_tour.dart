import 'tour_lessons.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_icons/solar_icons.dart';
import '../../core/theme/app_theme.dart';

final appTourReplay = ValueNotifier<int>(0);

class AppTourHost extends StatefulWidget {
  const AppTourHost(
      {super.key,
      required this.child,
      required this.userId,
      required this.showHome,
      this.onPageChanged});
  final Widget child;
  final String? userId;
  final VoidCallback showHome;
  final ValueChanged<int>? onPageChanged;
  @override
  State<AppTourHost> createState() => _AppTourHostState();
}

class _AppTourHostState extends State<AppTourHost> {
  static const steps = introductoryTourLessons;
  final _contentScroll = ScrollController();
  Timer? _timer;
  int? _step;
  Rect? _target;
  @override
  void initState() {
    super.initState();
    appTourReplay.addListener(_replay);
    _check();
  }

  Future<void> _check() async {
    final uid = widget.userId;
    if (uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || prefs.getBool('app_tour_v2:$uid') == true) return;
    _timer = Timer(const Duration(milliseconds: 700), _replay);
  }

  void _replay() {
    if (!mounted || _step != null) return;
    _timer?.cancel();
    widget.showHome();
    _timer =
        Timer.periodic(const Duration(milliseconds: 500), (_) => _measure());
    setState(() {
      _step = 0;
      _target = null;
    });
  }

  void _measure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _step == null) return;
      Rect? rect;
      final host = context.findRenderObject();
      void visit(Element element) {
        if (element.widget.key == ValueKey(steps[_step!].target)) {
          final box = element.findRenderObject();
          if (box is RenderBox && box.hasSize && host is RenderBox) {
            rect =
                host.globalToLocal(box.localToGlobal(Offset.zero)) & box.size;
          }
          return;
        }
        element.visitChildren(visit);
      }

      context.visitChildElements(visit);
      if (mounted && rect != _target) setState(() => _target = rect);
    });
  }

  void _move(int value) {
    final target = steps[value].target;
    widget.onPageChanged?.call(target == 'navigation-tab-1'
        ? 1
        : target == 'navigation-tab-2'
            ? 2
            : 0);
    if (_contentScroll.hasClients) _contentScroll.jumpTo(0);
    setState(() {
      _step = value;
      _target = null;
    });
  }

  Future<void> _finish() async {
    _timer?.cancel();
    setState(() => _step = null);
    final uid = widget.userId;
    if (uid != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('app_tour_v2:$uid', true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    appTourReplay.removeListener(_replay);
    _contentScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_step != null) _measure();
    final step = _step;
    return PopScope(
      canPop: step == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && step != null) _finish();
      },
      child: Stack(fit: StackFit.expand, children: [
        ExcludeSemantics(excluding: step != null, child: widget.child),
        if (step != null) ...[
          Positioned.fill(
              child: AbsorbPointer(
                  child: CustomPaint(painter: _TourShade(_target)))),
          SafeArea(
              child: Align(
            alignment: _target != null &&
                    _target!.center.dy > MediaQuery.sizeOf(context).height * .55
                ? Alignment.topCenter
                : Alignment.bottomCenter,
            child: Padding(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: 440,
                      maxHeight: MediaQuery.sizeOf(context).height * .65),
                  child: Material(
                    color: AppColors.navy,
                    borderRadius: BorderRadius.circular(28),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Icon(SolarIconsOutline.infoCircle,
                                      color: AppColors.primaryLight, size: 20),
                                  const SizedBox(width: 8),
                                  Text('${step + 1} / ${steps.length}',
                                      style: const TextStyle(
                                          color: AppColors.primaryLight)),
                                  const SizedBox(width: 8),
                                  PopupMenuButton<int>(
                                      tooltip: 'أقسام الجولة',
                                      onSelected: _move,
                                      itemBuilder: (_) => [
                                            for (var i = 0;
                                                i < steps.length;
                                                i++)
                                              if (i == 0 ||
                                                  steps[i].chapter !=
                                                      steps[i - 1].chapter)
                                                PopupMenuItem(
                                                    value: i,
                                                    child:
                                                        Text(steps[i].chapter))
                                          ],
                                      child: const Padding(
                                          padding: EdgeInsets.all(10),
                                          child: Text('الأقسام',
                                              style: TextStyle(
                                                  color: AppColors
                                                      .primaryLight)))),
                                  TextButton(
                                      onPressed: _finish,
                                      child: const Text('تخطي')),
                                ]),
                            LinearProgressIndicator(
                                value: (step + 1) / steps.length,
                                minHeight: 3,
                                color: AppColors.primary,
                                backgroundColor: AppColors.darkPrimaryTint),
                            const SizedBox(height: 12),
                            Flexible(
                                child: SingleChildScrollView(
                                    controller: _contentScroll,
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(steps[step].chapter,
                                              style: const TextStyle(
                                                  color: AppColors.primaryLight,
                                                  fontSize: 12)),
                                          const SizedBox(height: 5),
                                          Semantics(
                                              liveRegion: true,
                                              header: true,
                                              child: Text(steps[step].title,
                                                  style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 21,
                                                      fontWeight:
                                                          FontWeight.w700))),
                                          const SizedBox(height: 10),
                                          Text(steps[step].body,
                                              style: const TextStyle(
                                                  color: Colors.white70,
                                                  height: 1.65,
                                                  fontSize: 15)),
                                          const SizedBox(height: 12),
                                          Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                  color:
                                                      AppColors.darkPrimaryTint,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          16)),
                                              child: Text(
                                                  'مثال عملي\n${steps[step].example}',
                                                  style: const TextStyle(
                                                      color: Colors.white,
                                                      height: 1.6,
                                                      fontSize: 14))),
                                        ]))),
                            const SizedBox(height: 12),
                            Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  if (step > 0)
                                    TextButton(
                                        onPressed: () => _move(step - 1),
                                        child: const Text('السابق')),
                                  FilledButton(
                                      onPressed: () {
                                        if (step == steps.length - 1) {
                                          _finish();
                                        } else {
                                          _move(step + 1);
                                        }
                                      },
                                      child: Text(step == steps.length - 1
                                          ? 'ابدأ الاستخدام'
                                          : 'التالي')),
                                ]),
                          ]),
                    ),
                  ),
                )),
          )),
        ],
      ]),
    );
  }
}

class _TourShade extends CustomPainter {
  const _TourShade(this.target);
  final Rect? target;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRect(Offset.zero & size);
    if (target != null) {
      final rect = RRect.fromRectAndRadius(
          target!.inflate(5), const Radius.circular(18));
      path.addRRect(rect);
      path.fillType = PathFillType.evenOdd;
      canvas.drawPath(
          path, Paint()..color = Colors.black.withValues(alpha: .76));
      canvas.drawRRect(
          rect,
          Paint()
            ..color = AppColors.primaryLight
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    } else {
      canvas.drawPath(
          path, Paint()..color = Colors.black.withValues(alpha: .76));
    }
  }

  @override
  bool shouldRepaint(_TourShade oldDelegate) => target != oldDelegate.target;
}
