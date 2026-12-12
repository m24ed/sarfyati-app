import 'package:sarfiyat_app/features/savings/domain/savings_models.dart';

class SavingsDetailData {
  SavingsDetailData(this.jar, this.contributions, this.actor);
  final SharedSavings jar;
  final List<SavingsContribution> contributions;
  final String actor;
  bool get isOwner => jar.ownerUid == actor;
  late final total = savingsTotal(contributions);
  late final byPerson = savingsByParticipant(contributions);
  late final currentParticipants = jar.participants;
  late final names = {
    ...currentParticipants,
    for (final e in contributions) e.participant: e.participantName
  };
  double get progress => (total / jar.targetMinor).clamp(0, 1).toDouble();
}
