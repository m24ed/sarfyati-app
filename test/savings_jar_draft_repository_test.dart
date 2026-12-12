import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_jar_draft.dart';

void main() {
  late FakeFirebaseFirestore db;
  late AppRepository repo;
  SavingsJarDraft draft({DateTime? date, String purpose = 'travel'}) =>
      SavingsJarDraft.fromForm(
          title: ' رحلة ',
          detail: '',
          purpose: purpose,
          targetText: '',
          targetDate: date);
  setUp(() {
    db = FakeFirebaseFirestore();
    repo = AppRepository(
        firestore: db,
        auth: MockFirebaseAuth(
            mockUser: MockUser(
                uid: 'alice', email: 'Alice@example.com', displayName: 'Alice'),
            signedIn: true));
  });

  test('typed creation keeps repository defaults and retry behavior', () async {
    final date = DateTime(2026, 12, 3);
    await repo.saveSavingsJarDraft('alice', 'jar', draft(date: date),
        isNew: true);
    final ref = db.doc('shared_savings/jar');
    final stored = (await ref.get()).data()!;
    expect(stored.keys.toSet(), {
      'ownerUid',
      'ownerName',
      'ownerEmail',
      'memberEmails',
      'virtualMembers',
      'archived',
      'createdAt',
      'updatedAt',
      'title',
      'detail',
      'purpose',
      'targetMinor',
      'targetDate',
    });
    expect(stored['ownerUid'], 'alice');
    expect(stored['ownerEmail'], 'alice@example.com');
    expect(stored['ownerName'], 'Alice');
    expect(stored['memberEmails'], isEmpty);
    expect(stored['virtualMembers'], isEmpty);
    expect(stored['archived'], false);
    expect(stored['targetDate'], Timestamp.fromDate(date));
    expect(stored['createdAt'], isA<Timestamp>());
    expect(stored['updatedAt'], isA<Timestamp>());
    await repo.saveSavingsJarDraft('alice', 'jar', draft(), isNew: true);
    expect((await ref.get()).data(), stored);
  });

  test('typed edit preserves legacy metadata and old archive caller', () async {
    await repo.saveSavingsJarDraft('alice', 'jar', draft(date: DateTime(2026)),
        isNew: true);
    final ref = db.doc('shared_savings/jar');
    await ref.update({
      'memberEmails': ['bob@example.com'],
      'virtualMembers': {'v1': 'سارة'},
      'legacyMarker': 'keep'
    });
    final before = (await ref.get()).data()!;
    await repo.saveSavingsJar('alice', 'jar', {'archived': true}, isNew: false);
    await repo.saveSavingsJarDraft('alice', 'jar', draft(), isNew: false);
    final after = (await ref.get()).data()!;
    for (final key in [
      'ownerUid',
      'ownerName',
      'ownerEmail',
      'createdAt',
      'memberEmails',
      'virtualMembers',
      'legacyMarker'
    ]) {
      expect(after[key], before[key], reason: key);
    }
    expect(after['archived'], true);
    expect(after['targetDate'], isNull);
    expect(after['targetMinor'], 0);
  });

  test('session, ownership and complete-document validation still apply',
      () async {
    await expectLater(
        repo.saveSavingsJarDraft('bob', 'jar', draft(), isNew: true),
        throwsStateError);
    await expectLater(
        repo.saveSavingsJarDraft('alice', 'jar', draft(purpose: 'invalid'),
            isNew: true),
        throwsFormatException);
    expect((await db.doc('shared_savings/jar').get()).exists, false);
    await repo.saveSavingsJarDraft('alice', 'jar', draft(), isNew: true);
    await db.doc('shared_savings/jar').update({'ownerUid': 'bob'});
    await expectLater(
        repo.saveSavingsJarDraft('alice', 'jar', draft(), isNew: false),
        throwsStateError);
  });
}
