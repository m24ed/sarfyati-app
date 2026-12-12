import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_jar_draft.dart';

void main() {
  SavingsJarDraft draft(
          {String title = ' رحلة ', String target = '', DateTime? date}) =>
      SavingsJarDraft.fromForm(
          title: title,
          detail: ' تفاصيل ',
          purpose: 'travel',
          targetText: target,
          targetDate: date);

  test('draft contains normalized editable fields only', () {
    final date = DateTime(2026, 12, 1, 14, 15, 16, 123, 456);
    final value = draft(target: '1,250.25 د.ع', date: date);
    expect(value.title, 'رحلة');
    expect(value.detail, 'تفاصيل');
    expect(value.purpose, 'travel');
    expect(value.targetMinor, 125025);
    expect(identical(value.targetDate, date), isTrue);
  });

  test('optional target remains zero and date remains null', () {
    expect(draft().targetMinor, 0);
    expect(draft().targetDate, isNull);
    expect(draft(target: '0').targetMinor, 0);
  });

  test('title trims before validation and preserves error and limit', () {
    for (final title in ['', '   ', 'س' * 101]) {
      expect(
          () => draft(title: title),
          throwsA(isA<FormatException>().having(
              (e) => e.message, 'message', 'أدخل اسمًا للحصالة حتى 100 حرف')));
    }
    expect(draft(title: ' ${'س' * 100} ').title.length, 100);
    expect(
        () => draft(title: '', target: 'bad'),
        throwsA(isA<FormatException>().having((e) => e.message, 'first error',
            'أدخل اسمًا للحصالة حتى 100 حرف')));
  });

  test('amount parsing preserves empty versus whitespace and invalid errors',
      () {
    for (final value in [' ', 'bad']) {
      expect(
          () => draft(target: value),
          throwsA(isA<FormatException>()
              .having((e) => e.message, 'message', 'المبلغ غير صالح')));
    }
    for (final value in ['-1', 'NaN', 'Infinity', '1000000000001']) {
      expect(
          () => draft(target: value),
          throwsA(isA<FormatException>()
              .having((e) => e.message, 'message', 'أدخل مبلغًا صالحًا')));
    }
  });

  test('target retains existing minor-unit rounding and upper bound', () {
    expect(draft(target: '0.001').targetMinor, 0);
    expect(draft(target: '1.235').targetMinor, 124);
    expect(draft(target: '1000000000000').targetMinor, 100000000000000);
  });
}
