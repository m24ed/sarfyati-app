import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/widgets/ui_kit.dart';
import 'package:sarfiyat_app/features/profile/privacy_page.dart';
import 'package:sarfiyat_app/features/profile/help_pages.dart';

void main() {
  testWidgets('empty state stays centered and wraps Arabic on narrow screens',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
                child: Scaffold(
                    body: Stack(children: const [
                  EmptyState(
                      icon: Icons.archive,
                      title: 'الأرشيف فارغ',
                      message:
                          'اختر حسابًا نشطًا من الزر أدناه لإضافته إلى الأرشيف.')
                ]))))));
    expect(tester.getCenter(find.byIcon(Icons.archive)).dx, 160);
    expect(
        tester
            .getRect(find
                .text('اختر حسابًا نشطًا من الزر أدناه لإضافته إلى الأرشيف.'))
            .left,
        greaterThanOrEqualTo(24));
    expect(tester.takeException(), isNull);
  });
  testWidgets('help uses user-facing offline wording and real support contact',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HelpCenterPage()));
    await tester.tap(find.text('هل تعمل البيانات دون إنترنت؟'));
    await tester.pumpAndSettle();
    expect(find.textContaining('كاش محلي'), findsNothing);
    expect(
        find.textContaining('يحتاج ترحيل الأموال إلى اتصال'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining(supportEmail), 250);
    expect(find.textContaining(supportEmail), findsOneWidget);
  });
  testWidgets('privacy stays concise and hides implementation details',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacyPage()));
    await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'طلب حذف الحساب والبيانات'), 650);
    expect(find.text('البيانات المحفوظة', skipOffstage: false), findsOneWidget);
    expect(find.text('المشاركة والتحكم', skipOffstage: false), findsOneWidget);
    expect(find.textContaining('لا نقرأ رسائلك', skipOffstage: false),
        findsOneWidget);
    expect(find.textContaining('Firebase'), findsNothing);
    expect(find.textContaining('Supabase'), findsNothing);
    expect(find.textContaining('المطوّر:'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'طلب حذف الحساب والبيانات'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
