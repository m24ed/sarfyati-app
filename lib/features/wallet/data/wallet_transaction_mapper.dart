import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/domain_models.dart';

class WalletTransactionMapper {
  static WalletTransactionRecord fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) =>
      fromMap(
        doc.id,
        doc.data() ?? const <String, dynamic>{},
      );

  static WalletTransactionRecord fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    return WalletTransactionRecord(
      id: id,
      title: map['title'] as String? ?? 'حركة محفظة',
      amount: numberFrom(map['amount']),
      type: map['type'] as String? ?? 'deposit',
      date: dateFrom(map['date'] ?? map['createdAt']),
      createdAt: map['createdAt'] == null ? null : dateFrom(map['createdAt']),
      source: map['source'] as String? ?? '',
      accountId: map['accountId'] as String?,
      treasuryId: map['treasuryId'] as String?,
      relatedOperationId: map['relatedOperationId'] as String?,
      listId: map['listId'] as String?,
      expenseId: map['expenseId'] as String?,
    );
  }
}
