import 'package:sarfiyat_app/features/savings/domain/savings_models.dart';
import 'savings_jar_draft.dart';

typedef SavingsUser = ({
  String uid,
  String? email,
  String? displayName,
  bool emailVerified
});

/// One invocation records the contribution and its financial effects atomically.
typedef RecordSavingsContribution = Future<void> Function(
  String actor,
  String jarId,
  String entryId, {
  required String participantKey,
  required int amountMinor,
  required DateTime date,
  required String note,
});

abstract interface class SavingsRepository {
  SavingsUser? get currentUser;
  Stream<String?> get authChanges;
  Future<void> refreshVerification();
  Future<void> sendVerification();

  String newSavingsJarId();
  String newSavingsContributionId(String jarId);
  Stream<List<SharedSavings>> watchOwnedSavings(String owner);
  Stream<List<SharedSavings>> watchJoinedSavings(String email);
  Stream<SharedSavings?> watchSavingsJar(String id);
  Stream<List<SavingsContribution>> watchSavingsContributions(String id);
  Future<void> saveSavingsJarDraft(
      String actor, String id, SavingsJarDraft draft,
      {required bool isNew});
  Future<void> addParticipant(String actor, String jarId, String value,
      {required bool isVirtual});
  Future<void> removeParticipant(String actor, String jarId, String email);
  Future<void> setArchived(String actor, String jarId, bool archived);
  RecordSavingsContribution get recordContribution;
}
