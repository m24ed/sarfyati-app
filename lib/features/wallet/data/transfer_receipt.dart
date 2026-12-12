part of '../../../data/app_repository.dart';

void _verifyTransferReceipt(
    DocumentSnapshot<Map<String, dynamic>> marker,
    DocumentReference<Map<String, dynamic>> operation,
    Map<String, dynamic>? receipt,
    TransferIntent intent,
    String actor) {
  if (marker.data()?['references'] is! List ||
      !(marker.data()!['references'] as List).contains(operation.path)) {
    throw TransferConflict();
  }

  if (receipt == null ||
      receipt['transferVersion'] != 2 ||
      receipt['operationId'] != intent.id ||
      receipt['createdByUid'] != actor ||
      receipt['accountId'] != intent.account ||
      receipt['treasuryId'] != intent.treasury ||
      receipt['amount'] != intent.amount ||
      receipt['direction'] != intent.direction ||
      !['posted', 'reversed'].contains(receipt['status'])) {
    throw TransferConflict();
  }
}
