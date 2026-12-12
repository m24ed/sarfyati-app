import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';

void main() {
  final account = FinancialAccount(
    id: 'account-1',
    name: 'زيارة الأربعين',
    description: '',
    ownerUid: 'owner-uid',
    archived: false,
    totalExpenses: 500000,
    createdAt: DateTime(2026, 7, 28),
  );
  final list = ExpenseListRecord(
    id: 'list-1',
    name: 'قائمة المشتريات',
    kind: ListKind.regular,
    createdByUid: 'creator-uid',
    total: 300000,
    createdAt: DateTime(2026, 7, 28),
    participantEmails: const ['participant@example.com'],
  );

  AppUserProfile profile(String uid, String email) => AppUserProfile(
        uid: uid,
        name: uid,
        email: email,
        role: 'client',
        accountIds: const ['account-1'],
      );

  test('only the account owner can see every list entry', () {
    expect(
      canViewAllListEntries(
        account,
        list,
        profile('owner-uid', 'owner@example.com'),
      ),
      isTrue,
    );
    expect(
      canViewAllListEntries(
        account,
        list,
        profile('creator-uid', 'creator@example.com'),
      ),
      isFalse,
    );
  });

  test('a shared participant can only query entries created by them', () {
    final participant = profile('participant-uid', 'participant@example.com');

    expect(list.isSharedWith(participant), isTrue);
    expect(canViewAllListEntries(account, list, participant), isFalse);
  });
}
