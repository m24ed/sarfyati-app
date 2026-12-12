import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/theme/app_identity.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/desktop_detail_workspace.dart'
    show isDesktopDashboard;

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  static const _appName = isDesktopDashboard ? desktopAppName : 'صرفياتي';
  late final AnimationController _animation;
  Timer? _watchdog;
  bool _showContinue = false;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await Get.find<SessionController>().bootstrap();
      } catch (_) {
        if (mounted) setState(() => _showContinue = true);
      }
    });
    _watchdog = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showContinue = true);
    });
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.navy,
          ),
          child: Center(
            child: FadeTransition(
              opacity: CurvedAnimation(
                parent: _animation,
                curve: Curves.easeOut,
              ),
              child: ScaleTransition(
                scale: Tween(begin: .85, end: 1.0).animate(
                  CurvedAnimation(
                      parent: _animation, curve: Curves.easeOutBack),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .16),
                            blurRadius: 32,
                            offset: const Offset(0, 16),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: Image.asset(
                          'assets/images/app_icon.png',
                          fit: BoxFit.cover,
                          semanticLabel: 'شعار $_appName',
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      _appName,
                      style:
                          Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'كل أموالك في صورة أوضح',
                      style: TextStyle(color: Colors.white70),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: _showContinue
                          ? Padding(
                              padding: const EdgeInsets.only(top: 28),
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppColors.primary,
                                ),
                                onPressed: Get.find<SessionController>()
                                    .continueFromSplash,
                                child: const Text('متابعة'),
                              ),
                            )
                          : const Padding(
                              padding: EdgeInsets.only(top: 30),
                              child: SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
