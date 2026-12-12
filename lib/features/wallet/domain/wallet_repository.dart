import 'dart:typed_data';
import '../../../core/models/financial_read_models.dart';
import 'wallet_transaction.dart';
import '../../../core/models/list_receipt.dart';

abstract interface class WalletRepository {
  String get uid;
  Stream<List<FinancialAccount>> watchAccounts(AppUserProfile profile,
      {bool archived = false});
  Stream<double> watchWalletBalance();
  Stream<List<ExpenseListRecord>> watchWalletLists({bool archived = false});
  Future<void> setWalletListArchived(String listId, bool archived);
  Future<void> resetWalletBalance();
  Stream<List<ExpenseRecord>> watchWalletExpenses(String listId);
  Stream<List<ListReceipt>> watchReceipts(ReceiptScope scope,
      {required bool isAccountOwner});
  Future<Uint8List> readReceipt(ReceiptScope scope, ListReceipt receipt);
  Stream<List<TreasuryRecord>> watchTreasuries(String accountId,
      {String? ownerUid});
  Future<void> transferTreasuryWallet({
    required String accountId,
    required String treasuryId,
    required double amount,
    required bool toWallet,
    String? operationId,
  });
  Future<void> reorderWalletLists({
    required List<String> orderedIds,
  });
  Future<String> createWalletList(String name);
  Future<void> updateWalletListName({
    required String listId,
    required String name,
  });
  Future<void> deleteWalletList(ExpenseListRecord list);
  Stream<List<WalletTransactionRecord>> watchWalletTransactions();
  Future<void> deleteWalletTransaction(WalletTransactionRecord requestedEntry);
  Future<void> updateWalletExpense({
    required ExpenseListRecord list,
    required ExpenseRecord expense,
    required String itemName,
    required double unitPrice,
    required double quantity,
    required DateTime date,
  });
  Future<void> deleteWalletExpense({
    required ExpenseListRecord list,
    required ExpenseRecord expense,
  });
  Future<void> addWalletMoney({
    required double amount,
    required String source,
    required DateTime date,
  });
  Future<void> addWalletExpense({
    required ExpenseListRecord list,
    required String itemName,
    required double unitPrice,
    required double quantity,
    required DateTime date,
  });
  Future<void> moveExpense({
    String? accountId,
    required String expenseId,
    required String sourceListId,
    required String destinationListId,
  });
}
