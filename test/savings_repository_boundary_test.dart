import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/savings/data/app_savings_repository.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_repository.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_jar_draft.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_form_inputs.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_contribution_errors.dart';
import 'package:sarfiyat_app/core/errors/save_error_message.dart';

void main() {
  late FakeFirebaseFirestore db;
  late AppRepository app;
  late SavingsRepository repo;
  const actor = 'alice', id = 'trip', wallet = 'users/alice/wallets/personal';
  final date = DateTime.utc(2020, 1, 2);
  AppRepository session(String uid) => AppRepository(
      firestore: db,
      auth: MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(
              uid: uid,
              displayName: uid,
              email: '$uid@example.com',
              isEmailVerified: true)));
  SavingsJarDraft draft(String title) => SavingsJarDraft.fromForm(
      title: title,
      detail: '',
      purpose: 'travel',
      targetDate: null,
      targetText: '');
  setUp(() async {
    db = FakeFirebaseFirestore();
    app = session(actor);
    repo = AppSavingsRepository(app,
        recordContribution: app.addSavingsContribution);
    await repo.saveSavingsJarDraft(actor, id, draft('رحلة'), isNew: true);
    await db.doc(wallet).set({'balance': 100.0, 'dataVersion': 2});
  });
  Future<void> pay(
          {String key = 'owner:alice',
          int amount = 2025,
          String entry = 'one'}) =>
      repo.recordContribution(actor, id, entry,
          participantKey: key, amountMinor: amount, date: date, note: ' سفر ');
  Future<void> expectMoney(double balance, int entries) async {
    expect((await db.doc(wallet).get())['balance'], balance);
    expect((await db.collection('$wallet/transactions').get()).size, entries);
    expect(
        (await db.collection('$wallet/balance_entries').get()).size, entries);
    expect((await repo.watchSavingsContributions(id).first).length, entries);
  }

  for (final (text, minor) in [
    ('20', 2000),
    ('20.25', 2025),
    ('0.01', 1),
    ('1.10', 110),
    ('99.99', 9999),
  ]) {
    test('form and repository preserve the funding units for $text', () async {
      final input = SavingsContributionInput.fromForm(
          participantKey: 'owner:alice', amountText: text, date: date, note: '');
      expect(input.amountMinor, minor);
      await pay(amount: input.amountMinor);
      final amount = minor / 100;
      final after = 100.0 - amount;
      await expectMoney(after, 1);
      final movement = (await db.collection('$wallet/transactions').get()).docs.single;
      final ledger = (await db.collection('$wallet/balance_entries').get()).docs.single;
      final contribution = (await repo.watchSavingsContributions(id).first).single;
      expect(contribution.amountMinor, isA<int>());
      expect(contribution.amountMinor, minor);
      expect(movement['amount'], isA<double>());
      expect(movement['amount'], amount);
      expect(ledger['balance'], after);
      expect(ledger['delta'], after - 100.0);
    });
  }

  test('contract reads and edits the same documents as legacy callers',
      () async {
    expect(await repo.watchSavingsJar('missing').first, isNull);
    expect((await repo.watchOwnedSavings(actor).first).single.id, id);
    await repo.saveSavingsJarDraft(actor, id, draft('العائلة'), isNew: false);
    expect((await app.watchSavingsJar(id).first)!.title, 'العائلة');
    await app.saveSavingsJar(actor, id, {'archived': true}, isNew: false);
    expect((await repo.watchSavingsJar(id).first)!.archived, true);
    await repo.setArchived(actor, id, false);
    expect((await app.watchSavingsJar(id).first)!.archived, false);
    await repo.setArchived(actor, id, true);
    expect((await app.watchSavingsJar(id).first)!.archived, true);
  });
  test('membership changes affect the original joined query and jar', () async {
    await repo.addParticipant(actor, id, ' Bob@example.com ', isVirtual: false);
    await repo.addParticipant(actor, id, 'سارة', isVirtual: true);
    final jar = (await repo.watchJoinedSavings('bob@example.com').first).single;
    expect(jar.virtualMembers.values, ['سارة']);
    expect(jar.emails, ['bob@example.com']);
    await repo.removeParticipant(actor, id, 'bob@example.com');
    expect(await repo.watchJoinedSavings('bob@example.com').first, isEmpty);
    expect((await app.watchSavingsJar(id).first)!.virtualMembers,
        jar.virtualMembers);
  });
  test('adapter invokes exactly the injected contribution command', () async {
    final calls = <List<Object>>[];
    repo = AppSavingsRepository(app, recordContribution: (actor, jarId, entryId,
        {required participantKey,
        required amountMinor,
        required date,
        required note}) async {
      calls.add(
          [actor, jarId, entryId, participantKey, amountMinor, date, note]);
    });
    await pay();
    expect(calls, [
      [actor, id, 'one', 'owner:alice', 2025, date, ' سفر ']
    ]);
    await expectMoney(100, 0);
  });
  test('retry via legacy and contract entry points debits only once', () async {
    await pay();
    await app.addSavingsContribution(actor, id, 'one',
        participantKey: 'owner:alice',
        amountMinor: 2025,
        date: date,
        note: 'سفر');
    await pay();
    await expectMoney(79.75, 1);
    final saved = (await repo.watchSavingsContributions(id).first).single;
    final movement =
        (await db.collection('$wallet/transactions').get()).docs.single;
    final ledger =
        (await db.collection('$wallet/balance_entries').get()).docs.single;
    expect(saved.walletTransactionId, movement.id);
    expect(saved.fundingOwnerUid, actor);
    expect(movement['savingsContributionId'], saved.id);
    expect(ledger['sourceId'], saved.id);
    expect(ledger['delta'], -20.25);
    expect(ledger['balance'], 79.75);
    expect(ledger['previousBalance'], 100);
    await expectLater(
        pay(amount: 2026), throwsA(isA<SavingsContributionConflict>()));
    await expectMoney(79.75, 1);
  });
  test('insufficient funds reject the complete operation with original message',
      () async {
    await expectLater(
        pay(amount: 10001),
        throwsA(isA<InsufficientSavingsFunds>().having(saveErrorMessage,
            'message', 'رصيد محفظتك غير كافٍ لهذه المساهمة')));
    await expectMoney(100, 0);
    expect((await db.doc(wallet).get()).data(),
        {'balance': 100.0, 'dataVersion': 2});
  });
  test('owner cannot fund an email member and archived jar rejects funding',
      () async {
    await repo.addParticipant(actor, id, 'bob@example.com', isVirtual: false);
    await expectLater(pay(key: 'email:bob@example.com'), throwsStateError);
    await repo.setArchived(actor, id, true);
    await expectLater(pay(), throwsStateError);
    await expectMoney(100, 0);
  });
  test('real member funds own wallet and virtual participant uses owner wallet',
      () async {
    await repo.addParticipant(actor, id, 'bob@example.com', isVirtual: false);
    await repo.addParticipant(actor, id, 'سارة', isVirtual: true);
    final virtualId =
        (await repo.watchSavingsJar(id).first)!.virtualMembers.keys.single;
    await pay(key: 'virtual:$virtualId');
    await expectMoney(79.75, 1);
    final bob = session('bob');
    final member = AppSavingsRepository(bob,
        recordContribution: bob.addSavingsContribution);
    const memberWallet = 'users/bob/wallets/personal';
    await db.doc(memberWallet).set({'balance': 60.0, 'dataVersion': 2});
    await member.recordContribution('bob', id, 'two',
        participantKey: 'email:bob@example.com',
        amountMinor: 1000,
        date: date,
        note: '');
    expect((await db.doc(memberWallet).get())['balance'], 50);
    expect((await db.doc(wallet).get())['balance'], 79.75);
    expect((await repo.watchSavingsContributions(id).first).length, 2);
  });
}
