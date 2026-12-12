import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/app_identity.dart';
import '../core/widgets/desktop_detail_workspace.dart' show isDesktopDashboard;
import '../core/widgets/desktop_motion.dart';
import '../core/widgets/ui_kit.dart';
import '../features/auth/auth_page.dart';
import '../features/home/home_shell.dart';
import '../features/desktop_dashboard/desktop_dashboard_page.dart';
import '../core/controllers/session_controller.dart';
import '../data/app_repository.dart';
import '../features/onboarding/onboarding_page.dart';
import '../features/splash/splash_page.dart';

abstract final class AppRoutes {
  static const splash = '/';
  static const onboarding = '/onboarding';
  static const auth = '/auth';
  static const home = '/home';
}

class SarfiyatApp extends StatelessWidget {
  const SarfiyatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: isDesktopDashboard ? desktopAppName : 'صرفيات',
      scaffoldMessengerKey: appScaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'IQ'),
      fallbackLocale: const Locale('ar', 'IQ'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('ar', 'IQ'), Locale('en')],
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      customTransition: isDesktopDashboard ? DesktopPageTransition() : null,
      transitionDuration: isDesktopDashboard
          ? desktopMotionDuration(context, desktopNavigation)
          : null,
      initialRoute: AppRoutes.splash,
      getPages: [
        GetPage(name: AppRoutes.splash, page: SplashPage.new),
        GetPage(name: AppRoutes.onboarding, page: OnboardingPage.new),
        GetPage(name: AppRoutes.auth, page: AuthPage.new),
        GetPage(
            name: AppRoutes.home,
            page: () => isDesktopDashboard
                ? DesktopDashboardPage(
                    session: Get.find<SessionController>(),
                    repository: Get.find<AppRepository>())
                : HomeShell()),
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: AppCanvas(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
