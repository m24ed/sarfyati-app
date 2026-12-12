import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/models/shared_savings.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/savings/data/app_savings_repository.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_repository.dart';
import 'package:sarfiyat_app/features/savings/shared_savings_page.dart';
import 'package:sarfiyat_app/features/savings/presentation/state/savings_detail_loader.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  tearDown(() => Get.reset());
  const fields = {
    'ownerUid': 'alice',
    'ownerEmail': 'alice@example.com',
    'ownerName': 'Alice',
    'title': 'رحلة',
    'detail': '',
    'purpose': 'travel',
    'targetMinor': 100,
    'memberEmails': ['bob@example.com'],
    'virtualMembers': {'v1': 'سارة'},
    'archived': false,
    'targetDate': null,
  };
  const jarPath = 'shared_savings/trip';
  Future<FakeFirebaseFirestore> open(WidgetTester tester,
      {String actor = 'alice', bool archived = false}) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = FakeFirebaseFirestore();
    await db.doc(jarPath).set({...fields, 'archived': archived});
    final app = AppRepository(
        firestore: db,
        auth: MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(
                uid: actor,
                displayName: actor,
                email: '$actor@example.com',
                isEmailVerified: true)));
    Get.put<SavingsRepository>(AppSavingsRepository(app,
        recordContribution: app.addSavingsContribution));
    await tester
        .pumpWidget(const GetMaterialApp(home: SavingsDetailPage(id: 'trip')));
    await tester.pumpAndSettle();
    return db;
  }

  testWidgets(
      'history waits for the jar, distinguishes missing, errors and empty',
      (tester) async {
    final jars = StreamController<SharedSavings?>.broadcast(sync: true);
    final history =
        StreamController<List<SavingsContribution>>.broadcast(sync: true);
    addTearDown(jars.close);
    addTearDown(history.close);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SavingsDetailLoader(
                jarStream: jars.stream,
                entries: history.stream,
                actor: 'alice',
                builder: (data) => Text('ready ${data.total}')))));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(history.hasListener, isFalse);
    jars.add(null);
    await tester.pump();
    expect(find.text('الحصالة غير موجودة'), findsOneWidget);
    jars.add(savingsJarFromFields('trip', fields));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('ready 0'), findsNothing);
    history.add([]);
    await tester.pump();
    expect(find.text('ready 0'), findsOneWidget);
    history.addError(StateError('history'));
    await tester.pump();
    expect(find.text('تعذر تحميل سجل المساهمات'), findsOneWidget);
    jars.addError(StateError('revoked'));
    await tester.pump();
    expect(find.text('الحصالة غير متاحة'), findsOneWidget);
    expect(history.hasListener, isFalse);
  });

  testWidgets(
      'owner opens existing forms and saves an edit and a virtual member',
      (tester) async {
    final db = await open(tester);
    expect(find.text('لا توجد مساهمات بعد.'), findsOneWidget);
    await tester.tap(find.text('تسجيل مساهمة'));
    await tester.pumpAndSettle();
    final form = tester
        .widget<SavingsContributionForm>(find.byType(SavingsContributionForm));
    expect(form.participants.keys, ['owner:alice', 'virtual:v1']);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة مشارك'));
    await tester.pumpAndSettle();
    expect(find.byType(SavingsMemberForm), findsOneWidget);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'مشارك جديد');
    await tester.tap(find.text('تأكيد الحفظ'));
    await tester.pumpAndSettle();
    expect(find.text('مشارك جديد'), findsOneWidget);
    await tester.tap(find.byTooltip('تعديل الحصالة'));
    await tester.pumpAndSettle();
    expect(find.byType(SavingsJarForm), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'عنوان جديد');
    await tester.tap(find.text('تأكيد الحفظ'));
    await tester.pumpAndSettle();
    expect((await db.doc(jarPath).get())['title'], 'عنوان جديد');
  });

  testWidgets('member can contribute only as self and cannot manage',
      (tester) async {
    await open(tester, actor: 'bob');
    expect(find.byTooltip('تعديل الحصالة'), findsNothing);
    expect(find.byTooltip('إزالة الوصول'), findsNothing);
    expect(find.text('إضافة مشارك'), findsNothing);
    expect(find.text('أرشفة الحصالة'), findsNothing);
    await tester.tap(find.text('تسجيل مساهمة'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<SavingsContributionForm>(
                find.byType(SavingsContributionForm))
            .participants,
        {'email:bob@example.com': 'bob'});
  });

  testWidgets(
      'archive confirmation toggles only after confirmation; owner can reopen',
      (tester) async {
    final db = await open(tester);
    await tester.tap(find.text('أرشفة الحصالة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect((await db.doc(jarPath).get())['archived'], false);
    await tester.tap(find.text('أرشفة الحصالة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أرشفة'));
    await tester.pumpAndSettle();
    expect((await db.doc(jarPath).get())['archived'], true);
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'تسجيل مساهمة'))
            .onPressed,
        isNull);
    expect(find.text('إضافة مشارك'), findsOneWidget);
    await tester.tap(find.text('إعادة فتح الحصالة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إعادة فتح'));
    await tester.pumpAndSettle();
    expect((await db.doc(jarPath).get())['archived'], false);
  });

  testWidgets(
      'history keeps repository order and former members remain visible',
      (tester) async {
    final db = await open(tester);
    for (final day in [1, 2]) {
      final date = Timestamp.fromDate(DateTime(2026, 11, day));
      await db.doc('$jarPath/contributions/$day').set({
        'participantKey': 'email:former@example.com',
        'participantName': 'Former',
        'actorName': 'Former',
        'amountMinor': 100,
        'note': 'دفعة $day',
        'date': date,
        'createdAt': date
      });
    }
    await tester.pumpAndSettle();
    expect(find.text('سجل المساهمات (2)'), findsOneWidget);
    expect(find.textContaining('وصول سابق'), findsOneWidget);
    expect(find.text('وصلتم للهدف 🎉'), findsOneWidget);
    expect(
        tester
            .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator))
            .value,
        1);
    expect(tester.getTopLeft(find.text('دفعة 2')).dy,
        lessThan(tester.getTopLeft(find.text('دفعة 1')).dy));
  });
}
