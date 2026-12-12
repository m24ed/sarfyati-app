import 'package:sarfiyat_app/features/savings/domain/savings_models.dart';
import '../../../data/app_repository.dart';
import '../domain/savings_jar_draft.dart';
import '../domain/savings_repository.dart';

/// Adapts the existing data access while financial writes use the injected command.
class AppSavingsRepository implements SavingsRepository {
  AppSavingsRepository(this._app, {required this.recordContribution});
  final AppRepository _app;
  @override
  final RecordSavingsContribution recordContribution;

  @override
  SavingsUser? get currentUser {
    final user = _app.currentUser;
    return user == null
        ? null
        : (
            uid: user.uid,
            email: user.email,
            displayName: user.displayName,
            emailVerified: user.emailVerified
          );
  }

  @override
  late final Stream<String?> authChanges =
      _app.authChanges.map((user) => user?.uid);
  @override
  Future<void> refreshVerification() async {
    await _app.currentUser?.reload();
    await _app.currentUser?.getIdToken(true);
  }

  @override
  Future<void> sendVerification() async {
    await _app.currentUser?.sendEmailVerification();
  }

  @override
  String newSavingsJarId() => _app.newSavingsJarId();
  @override
  String newSavingsContributionId(String jarId) =>
      _app.newSavingsContributionId(jarId);
  @override
  Stream<List<SharedSavings>> watchOwnedSavings(String owner) =>
      _app.watchOwnedSavings(owner);
  @override
  Stream<List<SharedSavings>> watchJoinedSavings(String email) =>
      _app.watchJoinedSavings(email);
  @override
  Stream<SharedSavings?> watchSavingsJar(String id) => _app.watchSavingsJar(id);
  @override
  Stream<List<SavingsContribution>> watchSavingsContributions(String id) =>
      _app.watchSavingsContributions(id);
  @override
  Future<void> saveSavingsJarDraft(
          String actor, String id, SavingsJarDraft draft,
          {required bool isNew}) =>
      _app.saveSavingsJarDraft(actor, id, draft, isNew: isNew);
  @override
  Future<void> setArchived(String actor, String jarId, bool archived) =>
      _app.saveSavingsJar(actor, jarId, {'archived': archived}, isNew: false);
  @override
  Future<void> addParticipant(String actor, String jarId, String value,
          {required bool isVirtual}) =>
      _app.changeSavingsMembers(actor, jarId,
          email: isVirtual ? null : value,
          virtualName: isVirtual ? value : null);
  @override
  Future<void> removeParticipant(String actor, String jarId, String email) =>
      _app.changeSavingsMembers(actor, jarId, email: email, remove: true);
}
