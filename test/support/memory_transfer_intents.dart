import 'package:sarfiyat_app/features/wallet/data/transfer_intent_store.dart';

class MemoryTransferIntents implements TransferIntentStore {
  final pending = <String, TransferIntent>{};
  bool loseAcknowledgement = false;
  @override
  Future<TransferIntent> reserve(String actor, TransferIntent proposal,
      {required bool explicitId}) async {
    final existing = pending.putIfAbsent(actor, () => proposal);
    if (!existing.matches(proposal) ||
        (explicitId && existing.id != proposal.id)) {
      throw TransferConflict();
    }
    return existing;
  }

  @override
  Future<void> finish(String actor, String id) async {
    if (loseAcknowledgement) {
      loseAcknowledgement = false;
      throw StateError('simulated lost acknowledgement');
    }
    if (pending[actor]?.id == id) pending.remove(actor);
  }
}
