export 'savings_validation.dart';

const savingsPurposes = <String, String>{
  'travel': 'سفر',
  'occasion': 'مناسبة',
  'project': 'مشروع',
  'purchase': 'شراء',
  'emergency': 'طوارئ',
  'other': 'أخرى'
};

class SharedSavings {
  SharedSavings(
      {required this.id,
      required this.title,
      required this.ownerUid,
      required this.ownerName,
      required this.ownerEmail,
      required this.purpose,
      required this.detail,
      required this.targetMinor,
      required this.archived,
      required List<String> emails,
      required Map<String, String> virtualMembers,
      this.targetDate})
      : emails = List.unmodifiable(emails),
        virtualMembers = Map.unmodifiable(virtualMembers);
  final String id, title, ownerUid, ownerName, ownerEmail, purpose, detail;
  final int targetMinor;
  final bool archived;
  final List<String> emails;
  final Map<String, String> virtualMembers;
  final DateTime? targetDate;
  Map<String, String> get participants => {
        'owner:$ownerUid': ownerName,
        ...{for (final e in emails) 'email:$e': e},
        ...{for (final e in virtualMembers.entries) 'virtual:${e.key}': e.value}
      };
}

class SavingsContribution {
  const SavingsContribution(
      {required this.id,
      required this.amountMinor,
      required this.participant,
      required this.participantName,
      required this.actorUid,
      required this.actorName,
      required this.note,
      required this.date,
      this.fundingOwnerUid,
      this.walletTransactionId,
      required this.recordedAt});
  final String? fundingOwnerUid, walletTransactionId;
  final String id, participant, participantName, actorUid, actorName, note;
  final int amountMinor;
  final DateTime date, recordedAt;
}

int savingsTotal(Iterable<SavingsContribution> entries) =>
    entries.fold<int>(0, (total, e) => total + e.amountMinor);
Map<String, int> savingsByParticipant(Iterable<SavingsContribution> entries) {
  final result = <String, int>{};
  for (final entry in entries) {
    result.update(entry.participant, (v) => v + entry.amountMinor,
        ifAbsent: () => entry.amountMinor);
  }
  return result;
}
