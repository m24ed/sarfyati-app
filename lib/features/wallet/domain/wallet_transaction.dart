class WalletTransactionRecord {
  const WalletTransactionRecord({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.date,
    required this.source,
    this.createdAt,
    this.accountId,
    this.treasuryId,
    this.relatedOperationId,
    this.listId,
    this.expenseId,
  });

  final String id;
  final String title;
  final double amount;
  final String type;
  final DateTime date;
  final DateTime? createdAt;
  final String source;
  final String? accountId;
  final String? treasuryId;
  final String? relatedOperationId;
  final String? listId;
  final String? expenseId;

  bool get isCredit => type == 'deposit' || type == 'transfer_from_treasury';
  bool get isSavingsTransfer =>
      type == 'transfer_to_savings' || type == 'refund_from_savings';
  bool get isExpense => type == 'expense';
  DateTime get addedAt => createdAt ?? date;
}

List<WalletTransactionRecord> sortWalletTransactionsByCreationNewest(
  Iterable<WalletTransactionRecord> transactions,
) =>
    transactions.toList()
      ..sort((a, b) {
        final byCreation = b.addedAt.compareTo(a.addedAt);
        return byCreation != 0 ? byCreation : b.id.compareTo(a.id);
      });
