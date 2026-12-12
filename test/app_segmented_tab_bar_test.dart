import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/core/widgets/ui_kit.dart';

void main() {
  setUpAll(() async {
    final fontLoader = FontLoader('IBMPlexSansArabic')
      ..addFont(
        rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
      )
      ..addFont(
        rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'),
      )
      ..addFont(
        rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'),
      )
      ..addFont(
        rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'),
      );
    await fontLoader.load();
  });

  testWidgets('account navigation uses the unified segmented control',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const DefaultTabController(
          length: 4,
          child: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: Center(
                child: SizedBox(
                  width: 360,
                  child: AppSegmentedTabBar(
                    labels: [
                      'القوائم',
                      'المصروف الخاص',
                      'العملاء',
                      'السلف الموزعة',
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('القوائم'), findsOneWidget);
    expect(find.text('المصروف الخاص'), findsOneWidget);
    expect(find.text('العملاء'), findsOneWidget);
    expect(find.text('السلف الموزعة'), findsOneWidget);
    await expectLater(
      find.byType(AppSegmentedTabBar),
      matchesGoldenFile('goldens/account_segmented_tab_bar.png'),
    );

    await tester.tap(find.text('العملاء'));
    await tester.pumpAndSettle();

    expect(
        DefaultTabController.of(tester.element(find.text('العملاء'))).index, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom actions share the same full width button',
      (tester) async {
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: AppBottomActionButton(
                label: 'إضافة عميل',
                icon: SolarIconsOutline.userPlusRounded,
                onPressed: () => pressed = true,
              ),
            ),
          ),
        ),
      ),
    );

    final button = find.byWidgetPredicate((widget) => widget is FilledButton);
    expect(tester.getSize(button).height, 54);
    await tester.tap(find.text('إضافة عميل'));
    expect(pressed, isTrue);
  });
}
