import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

/// Brand, interaction and financial semantics. Keep financial colors off large surfaces.
abstract final class AppColors {
  static const navy = Color(0xFF0B1026);
  static const primary = Color(0xFF4967F0);
  static const brandBlue = Color(0xFF4D6BFF);
  static const violet = Color(0xFF9670EF);
  static const headerGlow = Color(0xFF192653);
  static const financeGradient = [
    Color(0xFF172859),
    Color(0xFF0B1530),
    Color(0xFF080F22)
  ];
  static const darkPrimaryTint = Color(0xFF20294D);
  static const primaryDark = Color(0xFF344BCA);
  static const primaryDeep = Color(0xFF111A3D);
  static const primaryLight = Color(0xFFADB9FF);
  static const primaryTint = Color(0xFFEDF0FF);
  static const success = Color(0xFF2CB867);
  static const secondary = success;
  static const accent = Color(0xFFFFA136);
  static const danger = Color(0xFFD93645);
  static const secondaryText = Color(0xFF656875);
  static const lightBackground = Color(0xFFF7F8FC);
  static const darkBackground = Color(0xFF050609);
  static const darkSurface = Color(0xFF1A1B20);
  static const border = Color(0xFFE5E7EF);
  static const darkBorder = Color(0xFF30323C);
  static const darkMuted = Color(0xFFB9BBC7);
  static const successText = Color(0xFF15803D);
  static const successLight = Color(0xFF86EFAC);
  static const dangerLight = Color(0xFFFCA5A5);
  static const warning = Color(0xFFB45309);

  static Color foreground(BuildContext context, Color color) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (color == success) return dark ? successLight : successText;
    if (color == danger) return dark ? dangerLight : danger;
    if (color == primary || color == primaryDark) {
      return dark ? primaryLight : primaryDark;
    }
    if (color == accent || color == warning) return dark ? accent : warning;
    if (color == secondaryText) return dark ? darkMuted : secondaryText;
    return color;
  }
}

abstract final class AppMetrics {
  static const cardRadius = 18.0;
  static const controlRadius = 26.0;
  static const contentWidth = 1120.0;
  static const sheetWidth = 640.0;
}

abstract final class AppTheme {
  static ThemeData get dark => _theme(Brightness.dark);

  static ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
      primary: AppColors.primary,
      onPrimary: Colors.white,
      primaryContainer: dark ? const Color(0xFF20294D) : AppColors.primaryTint,
      onPrimaryContainer: dark ? AppColors.primaryLight : AppColors.primaryDark,
      secondary: dark ? AppColors.primaryLight : AppColors.primaryDark,
      secondaryContainer:
          dark ? const Color(0xFF20294D) : AppColors.primaryTint,
      onSecondaryContainer:
          dark ? AppColors.primaryLight : AppColors.primaryDark,
      surface: dark ? AppColors.darkSurface : Colors.white,
      onSurface: dark ? AppColors.lightBackground : AppColors.navy,
      onSurfaceVariant: dark ? AppColors.darkMuted : AppColors.secondaryText,
      outline: AppColors.secondaryText,
      outlineVariant: dark ? AppColors.darkBorder : AppColors.border,
      error: AppColors.danger,
      onError: Colors.white,
      errorContainer: dark ? const Color(0xFF452029) : const Color(0xFFFEF2F2),
      onErrorContainer: dark ? AppColors.dangerLight : AppColors.danger,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'IBMPlexSansArabic',
      scaffoldBackgroundColor:
          dark ? AppColors.darkBackground : AppColors.lightBackground,
      hoverColor: AppColors.primary.withValues(alpha: .06),
      focusColor: AppColors.primary.withValues(alpha: .16),
    );
    final typography = base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppMetrics.controlRadius));
    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppMetrics.controlRadius),
          borderSide: BorderSide(color: color, width: width),
        );
    return base.copyWith(
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (context) => Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: .10),
                border: Border.all(color: Colors.white.withValues(alpha: .22))),
            child: Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? SolarIconsOutline.arrowRight
                    : SolarIconsOutline.arrowLeft,
                size: 24)),
        closeButtonIconBuilder: (_) =>
            const Icon(SolarIconsOutline.closeCircle),
        drawerButtonIconBuilder: (_) =>
            const Icon(SolarIconsOutline.hamburgerMenu),
        endDrawerButtonIconBuilder: (_) =>
            const Icon(SolarIconsOutline.hamburgerMenu),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: dark ? AppColors.primaryLight : AppColors.primary,
        selectionColor: AppColors.primary.withValues(alpha: .24),
        selectionHandleColor: AppColors.primary,
      ),
      iconTheme: IconThemeData(size: 24, color: scheme.onSurface),
      iconButtonTheme: const IconButtonThemeData(
          style: ButtonStyle(iconSize: WidgetStatePropertyAll(24))),
      textTheme: typography.copyWith(
        headlineMedium: typography.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()]),
        headlineSmall: typography.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()]),
        titleLarge:
            typography.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium:
            typography.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        bodyMedium: typography.bodyMedium?.copyWith(
            height: 1.5, fontFeatures: const [FontFeature.tabularFigures()]),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        titleTextStyle: typography.titleLarge
            ?.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w700),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
            side: BorderSide(color: scheme.outlineVariant)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        errorStyle:
            TextStyle(color: dark ? AppColors.dangerLight : AppColors.danger),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: inputBorder(scheme.outlineVariant),
        enabledBorder: inputBorder(scheme.outlineVariant),
        disabledBorder:
            inputBorder(scheme.outlineVariant.withValues(alpha: .5)),
        focusedBorder: inputBorder(AppColors.primary, 2),
        errorBorder: inputBorder(AppColors.danger),
        focusedErrorBorder: inputBorder(AppColors.danger, 2),
      ),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
        minimumSize: const Size(0, 54),
        shape: shape,
        textStyle: typography.titleMedium,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: scheme.onSurface.withValues(alpha: .08),
        disabledForegroundColor: scheme.onSurface.withValues(alpha: .38),
      )),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 52),
        elevation: 0,
        shape: shape,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      )),
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        shape: shape,
        foregroundColor: dark ? AppColors.primaryLight : AppColors.primary,
      )),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: shape,
        side: BorderSide(color: scheme.outlineVariant),
        foregroundColor: dark ? AppColors.primaryLight : AppColors.primary,
      )),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        elevation: 0,
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(typography.labelMedium),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
        selectedIconTheme: IconThemeData(
            color: dark ? AppColors.primaryLight : AppColors.primary),
        selectedLabelTextStyle: typography.labelLarge?.copyWith(
            color: dark ? AppColors.primaryLight : AppColors.primary),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        unselectedLabelTextStyle:
            typography.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        constraints: const BoxConstraints(maxWidth: AppMetrics.sheetWidth),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppMetrics.controlRadius),
            side: BorderSide(color: scheme.outlineVariant)),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(
            dark ? AppColors.darkBackground : AppColors.lightBackground),
        headingTextStyle: typography.labelLarge
            ?.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w700),
        dataTextStyle: typography.bodyMedium?.copyWith(
            color: scheme.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()]),
        dividerThickness: .6,
        horizontalMargin: 20,
        columnSpacing: 24,
        dataRowMinHeight: 52,
        dataRowMaxHeight: double.infinity,
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: scheme.surface,
        selectedColor: scheme.primaryContainer,
        side: BorderSide(color: scheme.outlineVariant),
        shape: const StadiumBorder(),
        labelStyle: typography.labelLarge?.copyWith(color: scheme.onSurface),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.navy,
        behavior: SnackBarBehavior.floating,
        elevation: 2,
        contentTextStyle: typography.bodyMedium?.copyWith(color: Colors.white),
        shape: shape,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.brandBlue,
        linearTrackColor: scheme.outlineVariant,
        circularTrackColor: scheme.outlineVariant,
        borderRadius: BorderRadius.circular(99),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        fillColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.primary : null),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.primary : null),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius)),
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: dark ? AppColors.darkBorder : AppColors.navy,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: typography.bodySmall?.copyWith(color: Colors.white),
      ),
      dividerColor: scheme.outlineVariant,
    );
  }
}

/// Workly's blue header glow fades into a quiet canvas behind every route.
class AppCanvas extends StatelessWidget {
  const AppCanvas({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        gradient: RadialGradient(
          center: const Alignment(-.8, -1),
          radius: 1.1,
          colors: const [AppColors.headerGlow, AppColors.darkBackground],
          stops: const [0, .65],
        ),
      ),
      child: Theme(
        data: theme.copyWith(scaffoldBackgroundColor: Colors.transparent),
        child: child,
      ),
    );
  }
}
