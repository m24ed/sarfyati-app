import 'financial_field_values.dart';
import 'financial_read_models.dart';
export 'financial_read_models.dart';
export 'financial_field_values.dart';
export '../data/financial_read_mappers.dart';
export '../../features/wallet/domain/wallet_transaction.dart';
import 'package:cloud_firestore/cloud_firestore.dart';





class ClientRecord {
  const ClientRecord({
    required this.id,
    required this.name,
    required this.email,
    required this.uid,
    required this.isVirtual,
    this.directoryClientId,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String email;
  final String? uid;
  final bool isVirtual;
  final String? directoryClientId;
  final String? photoUrl;

  factory ClientRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return ClientRecord.fromMap(
      doc.id,
      doc.data() ?? const <String, dynamic>{},
    );
  }

  factory ClientRecord.fromMap(String id, Map<String, dynamic> map) {
    return ClientRecord(
      id: id,
      name: map['name'] as String? ?? 'عميل',
      email: map['email'] as String? ?? '',
      uid: map['uid'] as String?,
      isVirtual: map['isVirtual'] == true,
      directoryClientId: map['directoryClientId'] as String?,
      photoUrl: map['photoUrl'] as String?,
    );
  }
}

class ClientAccountSummary {
  const ClientAccountSummary({
    required this.account,
    required this.client,
    required this.advancesCount,
    required this.advancesTotal,
    required this.expensesTotal,
    required this.remainingBalance,
    required this.listsCount,
  });

  final FinancialAccount account;
  final ClientRecord client;
  final int advancesCount;
  final double advancesTotal;
  final double expensesTotal;
  final double remainingBalance;
  final int listsCount;

  bool get hasAmountDue => remainingBalance < 0;
  bool get isSettled => remainingBalance == 0;
  double get amountDue => remainingBalance.abs();
}

class ClientOverview {
  const ClientOverview({
    required this.client,
    required this.accounts,
  });

  final ClientRecord client;
  final List<ClientAccountSummary> accounts;

  String? get photoUrl =>
      client.photoUrl ??
      accounts
          .map((summary) => summary.client.photoUrl)
          .whereType<String>()
          .where((value) => value.isNotEmpty)
          .firstOrNull;

  double get advancesTotal => accounts.fold<double>(
        0,
        (total, summary) => total + summary.advancesTotal,
      );

  int get advancesCount => accounts.fold<int>(
        0,
        (total, summary) => total + summary.advancesCount,
      );

  double get expensesTotal => accounts.fold<double>(
        0,
        (total, summary) => total + summary.expensesTotal,
      );

  double get remainingBalance => accounts.fold<double>(
        0,
        (total, summary) => total + summary.remainingBalance,
      );

  int get listsCount => accounts.fold<int>(
        0,
        (total, summary) => total + summary.listsCount,
      );
}





bool expenseListIncludesClient(
  ExpenseListRecord list,
  ClientRecord client,
) {
  if (list.participantClientIds.contains(client.id)) return true;
  final email = client.email.trim().toLowerCase();
  if (email.isNotEmpty && list.participantEmails.contains(email)) return true;
  final clientUid = client.uid;
  return clientUid != null &&
      clientUid.isNotEmpty &&
      list.createdByUid == clientUid;
}

List<ExpenseListRecord> sortListsByRecentActivity(
  Iterable<ExpenseListRecord> lists,
) =>
    lists.toList()
      ..sort((a, b) {
        final byActivity = b.lastActivityAt.compareTo(a.lastActivityAt);
        return byActivity != 0 ? byActivity : b.id.compareTo(a.id);
      });

List<ExpenseListRecord> sortListsByCreationNewest(
  Iterable<ExpenseListRecord> lists,
) =>
    lists.toList()
      ..sort((a, b) {
        final byCreation = b.createdAt.compareTo(a.createdAt);
        return byCreation != 0 ? byCreation : b.id.compareTo(a.id);
      });

List<ExpenseListRecord> sortListsForDisplay(
  Iterable<ExpenseListRecord> lists,
) {
  final chronological = lists.toList()
    ..sort((a, b) {
      final byDate = a.createdAt.compareTo(b.createdAt);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
  final fallbackOrder = <String, int>{
    for (final entry in chronological.indexed) entry.$2.id: entry.$1,
  };
  return chronological
    ..sort((a, b) {
      final byOrder = (a.sortOrder ?? fallbackOrder[a.id]!)
          .compareTo(b.sortOrder ?? fallbackOrder[b.id]!);
      if (byOrder != 0) return byOrder;
      final byDate = a.createdAt.compareTo(b.createdAt);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
}

bool canViewAllListEntries(
  FinancialAccount account,
  ExpenseListRecord list,
  AppUserProfile profile,
) =>
    account.ownerUid == profile.uid;

class SublistRecord {
  const SublistRecord({
    required this.id,
    required this.name,
    required this.createdByUid,
    required this.total,
    required this.createdAt,
    this.listId = '',
    this.participantEmails = const [],
    this.participantClientIds = const [],
    this.sortOrder,
  });

  final String id;
  final String name;
  final String createdByUid;
  final double total;
  final DateTime createdAt;
  final String listId;
  final List<String> participantEmails;
  final List<String> participantClientIds;
  final int? sortOrder;

  factory SublistRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return SublistRecord.fromMap(
      doc.id,
      doc.data() ?? const <String, dynamic>{},
    );
  }

  factory SublistRecord.fromMap(String id, Map<String, dynamic> map) {
    return SublistRecord(
      id: id,
      name: map['name'] as String? ?? 'قائمة فرعية',
      createdByUid: map['createdByUid'] as String? ?? '',
      total: numberFrom(map['total']),
      createdAt: dateFrom(map['createdAt']),
      listId: map['listId'] as String? ?? '',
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

bool sublistIncludesClient(
  SublistRecord sublist,
  ClientRecord client,
) {
  if (sublist.participantClientIds.contains(client.id)) return true;
  final email = client.email.trim().toLowerCase();
  if (email.isNotEmpty && sublist.participantEmails.contains(email)) {
    return true;
  }
  final clientUid = client.uid;
  return clientUid != null &&
      clientUid.isNotEmpty &&
      sublist.createdByUid == clientUid;
}



bool expenseIsAttributedToClient({
  required ExpenseRecord expense,
  required ClientRecord client,
  required Iterable<SublistRecord> attributedSublists,
  Iterable<ExpenseListRecord> assignedLists = const [],
  Iterable<SublistRecord> allSublists = const [],
  Iterable<ClientRecord> allClients = const [],
}) {
  if (expense.settled) return false;
  if (expense.clientId != null) return expense.clientId == client.id;
  // Legacy owner-entered purchases follow a single assigned client. Never
  // attribute one shared purchase in full to several clients.
  final sublist = allSublists
      .where((item) =>
          item.id == expense.sublistId && item.listId == expense.listId)
      .firstOrNull;
  final parent =
      assignedLists.where((item) => item.id == expense.listId).firstOrNull;
  final candidates = allClients
      .where((item) => sublist != null &&
              (sublist.participantClientIds.isNotEmpty ||
                  sublist.participantEmails.isNotEmpty)
          ? sublistIncludesClient(sublist, item)
          : parent != null && expenseListIncludesClient(parent, item))
      .toList();
  if (candidates.length == 1) return candidates.single.id == client.id;
  if (candidates.length > 1) {
    return client.uid != null &&
        client.uid!.isNotEmpty &&
        expense.createdByUid == client.uid;
  }
  final clientUid = client.uid;
  final createdByClient = clientUid != null &&
      clientUid.isNotEmpty &&
      expense.createdByUid == clientUid;
  if (!client.isVirtual && client.email.trim().isNotEmpty) {
    if (!createdByClient) return false;
    if (expense.sublistId.isEmpty) return true;
  } else if (expense.sublistId.isEmpty) {
    return createdByClient;
  }
  return attributedSublists.any(
    (sublist) =>
        sublist.id == expense.sublistId &&
        (sublist.listId.isEmpty || sublist.listId == expense.listId),
  );
}

List<SublistRecord> sortSublistsForDisplay(
  Iterable<SublistRecord> sublists,
) {
  final chronological = sublists.toList()
    ..sort((a, b) {
      final byDate = a.createdAt.compareTo(b.createdAt);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
  final fallbackOrder = <String, int>{
    for (final entry in chronological.indexed) entry.$2.id: entry.$1,
  };
  return chronological
    ..sort((a, b) {
      final byOrder = (a.sortOrder ?? fallbackOrder[a.id]!)
          .compareTo(b.sortOrder ?? fallbackOrder[b.id]!);
      if (byOrder != 0) return byOrder;
      final byDate = a.createdAt.compareTo(b.createdAt);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
}

List<ExpenseRecord> sortExpensesByCreation(
  Iterable<ExpenseRecord> expenses,
) =>
    expenses.toList()
      ..sort((a, b) {
        final byCreation = a.addedAt.compareTo(b.addedAt);
        return byCreation != 0 ? byCreation : a.id.compareTo(b.id);
      });

List<ExpenseRecord> sortExpensesByCreationNewest(
  Iterable<ExpenseRecord> expenses,
) =>
    expenses.toList()
      ..sort((a, b) {
        final byCreation = b.addedAt.compareTo(a.addedAt);
        return byCreation != 0 ? byCreation : b.id.compareTo(a.id);
      });



class MoneyOperation {
  const MoneyOperation({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.date,
    required this.source,
    this.category = '',
    this.direction = '',
    this.clientId,
    this.treasuryId,
    this.createdByUid = '',
  });

  final String id;
  final String title;
  final double amount;
  final String type;
  final DateTime date;
  final String source;
  final String category;
  final String direction;
  final String? clientId;
  final String? treasuryId;
  final String createdByUid;

  factory MoneyOperation.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return MoneyOperation.fromMap(
      doc.id,
      doc.data() ?? const <String, dynamic>{},
    );
  }

  factory MoneyOperation.fromMap(String id, Map<String, dynamic> map) {
    return MoneyOperation(
      id: id,
      title: map['title'] as String? ?? 'عملية مالية',
      amount: numberFrom(map['amount']),
      type: map['type'] as String? ?? 'credit',
      date: dateFrom(map['date'] ?? map['createdAt']),
      source: map['source'] as String? ?? '',
      category: map['category'] as String? ?? '',
      direction: map['direction'] as String? ?? '',
      clientId: map['clientId'] as String?,
      treasuryId: map['treasuryId'] as String?,
      createdByUid: map['createdByUid'] as String? ?? '',
    );
  }
}

