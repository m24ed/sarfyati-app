enum ListKind { regular, private }

class AppUserProfile {
  const AppUserProfile({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    required this.accountIds,
    this.photoUrl,
  });

  final String uid;
  final String name;
  final String email;
  final String role;
  final List<String> accountIds;
  final String? photoUrl;

  bool get isOwner => role == 'owner';

}

class FinancialAccount {
  const FinancialAccount({
    required this.id,
    required this.name,
    required this.description,
    required this.ownerUid,
    this.ownerName = '',
    required this.archived,
    required this.totalExpenses,
    required this.createdAt,
    this.summaryClosed = false,
    this.summaryClosedAt,
    this.finalSummary,
    this.summaryReceived,
    this.summaryExpenses,
    this.fundDisposition,
    this.fundDestinationName,
  });

  final String id;
  final String name;
  final String description;
  final String ownerUid;
  final String ownerName;
  final bool archived;
  final double totalExpenses;
  final DateTime createdAt;
  final bool summaryClosed;
  final DateTime? summaryClosedAt;
  final double? finalSummary;
  final double? summaryReceived, summaryExpenses;
  final String? fundDisposition, fundDestinationName;

}

class TreasuryRecord {
  const TreasuryRecord({
    this.summarySettled = false,
    required this.id,
    required this.name,
    required this.balance,
    this.ownerUid = '',
  });

  final String id;
  final String name;
  final double balance;
  final bool summarySettled;
  final String ownerUid;

}

class ExpenseListRecord {
  const ExpenseListRecord({
    required this.id,
    required this.name,
    required this.kind,
    required this.createdByUid,
    required this.total,
    required this.createdAt,
    DateTime? lastActivityAt,
    this.participantEmails = const [],
    this.participantClientIds = const [],
    this.sortOrder,
  }) : lastActivityAt = lastActivityAt ?? createdAt;

  final String id;
  final String name;
  final ListKind kind;
  final String createdByUid;
  final double total;
  final DateTime createdAt;
  final DateTime lastActivityAt;
  final List<String> participantEmails;
  final List<String> participantClientIds;
  final int? sortOrder;

  bool isSharedWith(AppUserProfile profile) => participantEmails.contains(
        profile.email.trim().toLowerCase(),
      );

}

class ExpenseRecord {
  const ExpenseRecord({
    required this.id,
    required this.itemName,
    required this.unitPrice,
    required this.quantity,
    required this.total,
    required this.date,
    required this.createdByUid,
    required this.settled,
    required this.treasuryId,
    this.partySide = 'عليه',
    this.listId = '',
    this.sublistId = '',
    this.operationId,
    this.createdAt,
    this.clientId,
  });

  final String id;
  final String itemName;
  final double unitPrice;
  final double quantity;
  final double total;
  final DateTime date;
  final String createdByUid;
  final bool settled;
  final String? treasuryId;
  final String partySide;
  String get fundingLabel => partySide == 'له' ? 'من السلفة' : 'خارج السلفة';
  final String listId;
  final String sublistId;
  final String? operationId;
  final DateTime? createdAt;

  /// Null denotes a legacy purchase; empty denotes an explicitly direct one.
  final String? clientId;

  DateTime get addedAt => createdAt ?? date;

}

