import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_form_inputs.dart';

void main() {
  final date = DateTime(2026, 11, 25);
  SavingsContributionInput contribution(String amount) =>
      SavingsContributionInput.fromForm(
        participantKey: 'owner:alice',
        amountText: amount,
        date: date,
        note: '  مساهمة سفر  ',
      );

  test(
      'contribution preserves identity and date and normalizes amount and note',
      () {
    final input = contribution('1,250.25 د.ع');
    expect(input.amountMinor, 125025);
    expect(input.participantKey, 'owner:alice');
    expect(input.date, date);
    expect(input.note, 'مساهمة سفر');
  });

  test('contribution rejects invalid, non-finite and rounded-zero values', () {
    for (final value in [
      '',
      'abc',
      '0',
      '-1',
      'NaN',
      'Infinity',
      '0.001',
      '1000000000001'
    ]) {
      expect(() => contribution(value), throwsFormatException,
          reason: 'Must reject $value');
    }
    expect(contribution('0.01').amountMinor, 1);
  });

  test('real participant validates email without changing existing casing', () {
    final input =
        SavingsMemberInput.fromForm('  Alice@Example.com  ', isVirtual: false);
    expect(input.value, 'Alice@Example.com');
    expect(input.isVirtual, isFalse);
    expect(() => SavingsMemberInput.fromForm('alice', isVirtual: false),
        throwsFormatException);
  });

  test('virtual participant accepts a name and enforces existing length limit',
      () {
    expect(
        SavingsMemberInput.fromForm('  سارة  ', isVirtual: true).value, 'سارة');
    expect(() => SavingsMemberInput.fromForm(' ', isVirtual: true),
        throwsFormatException);
    expect(() => SavingsMemberInput.fromForm('س' * 81, isVirtual: true),
        throwsFormatException);
    expect(SavingsMemberInput.fromForm('س' * 80, isVirtual: true).value.length,
        80);
  });
}
