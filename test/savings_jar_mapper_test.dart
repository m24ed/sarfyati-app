import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_jar_draft.dart';
import 'package:sarfiyat_app/features/savings/data/savings_jar_mapper.dart';

void main() {
  test('mapper preserves the exact five legacy editable fields', () {
    final date = DateTime(2026, 12, 2, 8, 9, 10, 111, 222);
    final fields = SavingsJarMapper.toFields(SavingsJarDraft.fromForm(
        title: ' سفر ',
        detail: ' تفصيل ',
        purpose: 'travel',
        targetText: '500.75',
        targetDate: date));
    expect(fields, {
      'title': 'سفر',
      'detail': 'تفصيل',
      'purpose': 'travel',
      'targetMinor': 50075,
      'targetDate': Timestamp.fromDate(date),
    });
    expect(fields['targetMinor'], isA<int>());
    expect((fields['targetDate'] as Timestamp).toDate().microsecondsSinceEpoch,
        date.microsecondsSinceEpoch);
  });

  test('mapper preserves UTC instant and explicitly clears optional date', () {
    final date = DateTime.utc(2026, 12, 2, 23, 59, 12, 123, 456);
    SavingsJarDraft draft(DateTime? targetDate) => SavingsJarDraft.fromForm(
        title: 'هدف',
        detail: '',
        purpose: 'other',
        targetText: '',
        targetDate: targetDate);
    expect(SavingsJarMapper.toFields(draft(date))['targetDate'],
        Timestamp.fromMicrosecondsSinceEpoch(date.microsecondsSinceEpoch));
    expect(SavingsJarMapper.toFields(draft(null)), {
      'title': 'هدف',
      'detail': '',
      'purpose': 'other',
      'targetMinor': 0,
      'targetDate': null,
    });
  });
}
