import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/shared_savings.dart';

void main() {
  final data = <String, dynamic>{
    'ownerUid': 'a',
    'ownerName': 'أحمد',
    'ownerEmail': 'a@example.com',
    'title': 'رحلة',
    'detail': '',
    'purpose': 'travel',
    'targetMinor': 100000,
    'targetDate': null,
    'memberEmails': ['b@example.com'],
    'virtualMembers': {'v': 'سارة'},
    'archived': false
  };
  test('amounts use integer minor units and reject invalid numbers', () {
    expect(savingsMinor(1234.56), 123456);
    expect(savingsMinor(0.01), 1);
    for (final v in [double.nan, double.infinity, -1.0, 1e13]) {
      expect(() => savingsMinor(v), throwsFormatException);
    }
  });
  test('participants distinguish owner, email, and virtual identity', () {
    final jar = savingsJarFromFields('j', data);
    expect(jar.participants, {
      'owner:a': 'أحمد',
      'email:b@example.com': 'b@example.com',
      'virtual:v': 'سارة'
    });
    validateSharedSavings(data);
  });
  test(
      'validation rejects duplicate emails, self invitation and invalid members',
      () {
    for (final update in [
      {
        'memberEmails': ['b@example.com', 'b@example.com']
      },
      {
        'memberEmails': ['a@example.com']
      },
      {
        'memberEmails': ['bad']
      },
      {
        'virtualMembers': {'v': ''}
      },
      {'title': ''},
      {'targetMinor': -1}
    ]) {
      expect(() => validateSharedSavings({...data, ...update}),
          throwsFormatException);
    }
    expect(savingsEmail(' B@Example.com '), 'b@example.com');
  });
  test('totals preserve removed contributors and exact cents', () {
    final contributions = [
      for (final e in [
        ('email:b@example.com', 10),
        ('virtual:v', 20),
        ('email:b@example.com', 15)
      ])
        savingsContributionFromFields('id', {
          'amountMinor': e.$2,
          'participantKey': e.$1,
          'date': Timestamp.fromDate(DateTime(2026))
        })
    ];
    expect(savingsTotal(contributions), 45);
    expect(savingsByParticipant(contributions),
        {'email:b@example.com': 25, 'virtual:v': 20});
  });
}
