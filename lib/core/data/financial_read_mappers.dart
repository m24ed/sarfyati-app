import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/financial_read_models.dart';
import '../models/financial_field_values.dart';

class AppUserProfileMapper {
  static AppUserProfile fromMap(String id, Map<String, dynamic> map) {
    return AppUserProfile(
      uid: id,
      name: map['name'] as String? ?? 'مستخدم صرفياتي',
      email: map['email'] as String? ?? '',
      role: map['role'] as String? ?? 'owner',
      accountIds: (map['accountIds'] as List?)?.whereType<String>().toList() ??
          const [],
      photoUrl: map['photoUrl'] as String?,
    );
  }
}
class FinancialAccountMapper {
  static FinancialAccount fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return fromMap(
      doc.id,
      doc.data() ?? const <String, dynamic>{},
    );
  }

  static FinancialAccount fromMap(String id, Map<String, dynamic> map) {
    return FinancialAccount(
      id: id,
      name: map['name'] as String? ?? 'حساب مالي',
      description: map['description'] as String? ?? '',
      ownerUid: map['ownerUid'] as String? ?? '',
      ownerName: map['ownerName'] as String? ?? '',
      archived: map['archived'] == true,
      totalExpenses: numberFrom(map['totalExpenses']),
      createdAt: dateFrom(map['createdAt']),
      summaryClosed: map['summaryClosed'] == true,
      summaryReceived: (map['summaryReceived'] as num?)?.toDouble(),
      summaryExpenses: (map['summaryExpenses'] as num?)?.toDouble(),
      fundDisposition: map['fundDisposition'] as String?,
      fundDestinationName: map['fundDestinationName'] as String?,
      summaryClosedAt: map['summaryClosedAt'] == null
          ? null
          : dateFrom(map['summaryClosedAt']),
      finalSummary:
          map['finalSummary'] == null ? null : numberFrom(map['finalSummary']),
    );
  }
}
class TreasuryRecordMapper {
  static TreasuryRecord fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return fromMap(
      doc.id,
      doc.data() ?? const <String, dynamic>{},
    );
  }

  static TreasuryRecord fromMap(String id, Map<String, dynamic> map) {
    return TreasuryRecord(
      summarySettled: map['summarySettled'] == true,
      id: id,
      name: map['name'] as String? ?? 'الصندوق',
      balance: numberFrom(map['balance']),
      ownerUid: map['ownerUid'] as String? ?? '',
    );
  }
}
class ExpenseListRecordMapper {
  static ExpenseListRecord fromDoc(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    return fromMap(
      doc.id,
      doc.data() ?? const <String, dynamic>{},
    );
  }

  static ExpenseListRecord fromMap(String id, Map<String, dynamic> map) {
    return ExpenseListRecord(
      id: id,
      name: map['name'] as String? ?? 'قائمة صرفيات',
      kind: map['kind'] == 'private' ? ListKind.private : ListKind.regular,
      createdByUid: map['createdByUid'] as String? ?? '',
      total: numberFrom(map['total']),
      createdAt: dateFrom(map['createdAt']),
      lastActivityAt: map['lastActivityAt'] == null
          ? dateFrom(map['createdAt'])
          : dateFrom(map['lastActivityAt']),
      participantEmails: (map['participantEmails'] as List?)
              ?.whereType<String>()
              .map((email) => email.trim().toLowerCase())
              .toList() ??
          const [],
      participantClientIds: (map['participantClientIds'] as List?)
              ?.whereType<String>()
              .toList() ??
          const [],
      sortOrder: (map['sortOrder'] as num?)?.toInt(),
    );
  }
}
class ExpenseRecordMapper {
  static ExpenseRecord fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return fromMap(
      doc.id,
      doc.data() ?? const <String, dynamic>{},
    );
  }

  static ExpenseRecord fromMap(String id, Map<String, dynamic> map) {
    return ExpenseRecord(
      id: id,
      itemName: map['itemName'] as String? ?? 'مصروف',
      unitPrice: numberFrom(map['unitPrice']),
      quantity: numberFrom(map['quantity']),
      total: numberFrom(map['total']),
      date: dateFrom(map['date']),
      createdByUid: map['createdByUid'] as String? ?? '',
      settled: map['settled'] == true,
      treasuryId: map['treasuryId'] as String?,
      partySide: map['partySide'] as String? ?? 'عليه',
      listId: map['listId'] as String? ?? '',
      sublistId: map['sublistId'] as String? ?? '',
      operationId: map['operationId'] as String?,
      createdAt: map['createdAt'] == null ? null : dateFrom(map['createdAt']),
      clientId: map['clientId'] as String?,
    );
  }
}
