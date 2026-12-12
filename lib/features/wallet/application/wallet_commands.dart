import '../../../core/models/domain_models.dart';
import '../domain/wallet_repository.dart';
import '../domain/wallet_expense_draft.dart';

class WalletCommands {
  const WalletCommands(this.repository);
  final WalletRepository repository;
  Future<void> savePurchase(ExpenseListRecord list, WalletExpenseDraft draft,
      {ExpenseRecord? previous}) {
    if (previous == null) {
      return repository.addWalletExpense(
          list: list,
          itemName: draft.name,
          unitPrice: draft.unitPrice,
          quantity: draft.quantity,
          date: draft.date);
    }
    return repository.updateWalletExpense(
        list: list,
        expense: previous,
        itemName: draft.name,
        unitPrice: draft.unitPrice,
        quantity: draft.quantity,
        date: draft.date);
  }
}
