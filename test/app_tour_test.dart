import 'package:flutter/material.dart';
import 'package:sarfiyat_app/features/home/tour_lessons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sarfiyat_app/features/home/app_tour.dart';

void main() {
  testWidgets('tour shows once per user, supports back, skip and replay',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    var homeCalls = 0;
    Widget app(String uid) => MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: AppTourHost(
                userId: uid,
                showHome: () => homeCalls++,
                child: const Scaffold(
                    body: SizedBox(
                        key: ValueKey('hero-combined-balances'),
                        width: 250,
                        height: 90)))));
    await tester.pumpWidget(app('a'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('أهلًا بك في صرفيات'), findsOneWidget);
    await tester.tap(find.text('التالي'));
    await tester.pump();
    expect(find.text('رصيدك وأدواتك أمامك'), findsOneWidget);
    await tester.tap(find.text('السابق'));
    await tester.pump();
    expect(find.text('أهلًا بك في صرفيات'), findsOneWidget);
    await tester.tap(find.text('تخطي'));
    await tester.pump();
    expect(
        (await SharedPreferences.getInstance()).getBool('app_tour_v2:a'), true);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app('a'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('التالي'), findsNothing);
    appTourReplay.value++;
    await tester.pump();
    for (var i = 0; i < introductoryTourLessons.length - 1; i++) {
      await tester.tap(find.text('التالي'));
      await tester.pump();
    }
    await tester.tap(find.widgetWithText(FilledButton, 'ابدأ الاستخدام'));
    await tester.pump();
    expect(find.text('التالي'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app('b'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('أهلًا بك في صرفيات'), findsOneWidget);
    expect(homeCalls, 3);

    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
      'chapter menu jumps to detailed savings explanation on a narrow screen',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var page = -1;
    await tester.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
                data: const MediaQueryData(
                    size: Size(320, 640), textScaler: TextScaler.linear(1.4)),
                child: AppTourHost(
                    userId: null,
                    showHome: () {},
                    onPageChanged: (value) => page = value,
                    child: const Scaffold())))));
    appTourReplay.value++;
    await tester.pump();
    await tester.tap(find.text('الأقسام'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الحصالة المشتركة').last);
    await tester.pumpAndSettle();
    expect(find.text('ما هي الحصالة؟'), findsOneWidget);
    expect(page, 0);

    await tester.tap(find.text('التالي'));
    await tester.pump();
    expect(find.text('التقارير والمهام والإشعارات'), findsOneWidget);
    await tester.tap(find.text('تخطي'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
  });
}
