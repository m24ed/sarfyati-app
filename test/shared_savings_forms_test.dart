import 'dart:async';
import 'package:sarfiyat_app/features/savings/domain/savings_jar_draft.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/core/widgets/ui_kit.dart';
import 'package:sarfiyat_app/features/savings/presentation/forms/savings_jar_form.dart';
import 'package:sarfiyat_app/features/savings/presentation/forms/savings_member_form.dart';
import 'package:sarfiyat_app/features/savings/presentation/forms/savings_contribution_form.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  Future<void> open(WidgetTester tester, Widget form) async {
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () => showAppBottomSheet<void>(
                        context: context,
                        isDismissible: false,
                        builder: (_) => form),
                    child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'contribution validates amount and sends selected participant once',
      (tester) async {
    int count = 0;
    String? person;
    int? amount;
    final done = Completer<void>();
    await open(
        tester,
        SavingsContributionForm(
            participants: const {'virtual:v': 'سارة'},
            onSave: (p, a, d, n) {
              count++;
              person = p;
              amount = a;
              return done.future;
            }));
    await tester.ensureVisible(find.text('تأكيد الحفظ'));
    await tester.tap(find.text('تأكيد الحفظ'));
    await tester.pumpAndSettle();
    expect(count, 0);
    await tester.enterText(find.byType(TextField).first, '123.45');
    await tester.ensureVisible(find.text('تأكيد الحفظ'));
    await tester.tap(find.text('تأكيد الحفظ'));
    await tester.pump();
    expect(count, 1);
    expect(person, 'virtual:v');
    expect(amount, 12345);
    done.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SavingsContributionForm), findsNothing);
  });
  testWidgets('virtual participant uses a name without an email',
      (tester) async {
    String? name;
    bool? virtual;
    await open(tester, SavingsMemberForm(onSave: (v, b) async {
      name = v;
      virtual = b;
    }));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'سارة');
    await tester.ensureVisible(find.text('تأكيد الحفظ'));
    await tester.tap(find.text('تأكيد الحفظ'));
    await tester.pumpAndSettle();
    expect(name, 'سارة');
    expect(virtual, true);
  });
  testWidgets('new jar requires a title and supports optional target',
      (tester) async {
    SavingsJarDraft? saved;
    await open(tester, SavingsJarForm(onSave: (data) async {
      saved = data;
    }));
    await tester.ensureVisible(find.text('تأكيد الحفظ'));
    await tester.tap(find.text('تأكيد الحفظ'));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    await tester.enterText(find.byType(TextField).first, 'سفرتنا');
    await tester.ensureVisible(find.text('تأكيد الحفظ'));
    await tester.tap(find.text('تأكيد الحفظ'));
    await tester.pumpAndSettle();
    expect(saved!.title, 'سفرتنا');
    expect(saved!.targetMinor, 0);
  });
}
