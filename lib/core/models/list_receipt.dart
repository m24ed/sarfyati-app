

/// A receipt can belong to an account list, an account sublist, the personal
/// wallet, or one of the wallet shopping lists.
class ReceiptScope {
  const ReceiptScope.account({
    required this.accountId,
    required this.listId,
  })  : sublistId = null,
        isWalletRoot = false;

  const ReceiptScope.accountSublist({
    required this.accountId,
    required this.listId,
    required this.sublistId,
  }) : isWalletRoot = false;

  const ReceiptScope.wallet({required this.listId})
      : accountId = null,
        sublistId = null,
        isWalletRoot = false;

  const ReceiptScope.walletRoot()
      : accountId = null,
        listId = '',
        sublistId = null,
        isWalletRoot = true;

  final String? accountId;
  final String listId;
  final String? sublistId;
  final bool isWalletRoot;

  bool get isWallet => accountId == null;

  String listPath(String userId) {
    if (isWalletRoot) return 'users/$userId/wallets/personal';
    if (isWallet) {
      return 'users/$userId/wallets/personal/lists/$listId';
    }
    final list = 'accounts/$accountId/lists/$listId';
    return sublistId == null ? list : '$list/sublists/$sublistId';
  }

  String imagePath(String userId, String receiptId) =>
      '${listPath(userId)}/receipts/$userId/$receiptId';
}

class ListReceipt {
  const ListReceipt({
    required this.id,
    required this.createdByUid,
    required this.name,
    required this.contentType,
    required this.size,
    required this.createdAt,
  });
  final String id;
  final String createdByUid;
  final String name;
  final String contentType;
  final int size;
  final DateTime createdAt;

}
