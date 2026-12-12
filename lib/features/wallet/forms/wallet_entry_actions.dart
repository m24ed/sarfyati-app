part of '../wallet_page.dart';

Future<void> showWalletDepositDialog(
  BuildContext context,
  WalletRepository repository,
) async {
  final input = await showReceivedAdvanceInputDialog(
    context,
    title: 'إضافة أموال إلى المحفظة',
    sourceLabel: 'مصدر الأموال',
    submitLabel: 'إضافة',
  );
  if (input == null) return;
  try {
    await repository.addWalletMoney(
      amount: input.amount,
      source: input.source,
      date: input.date,
    );
    showSuccess('تمت إضافة الأموال إلى المحفظة');
  } catch (error) {
    showFailure(error);
  }
}

Future<void> showWalletExpenseDialog(
  BuildContext context,
  WalletRepository repository,
  ExpenseListRecord currentList,
) async {
  final draft = await showAppBottomSheet<WalletExpenseDraft>(
    context: context,
    builder: (_) => const _WalletExpenseSheet(),
  );
  if (draft == null) return;
  try {
    await WalletCommands(repository).savePurchase(currentList, draft);
    showSuccess('تمت إضافة المشتريات وخصمها من المحفظة');
  } catch (error) {
    showFailure(error);
  }
}

Future<void> _transferToTreasury(
  BuildContext context,
  WalletRepository repository,
  FinancialAccount account,
  TreasuryRecord treasury,
) async {
  final amount = await showTransferAmountDialog(
    context,
    title: 'ترحيل من المحفظة إلى الصندوق',
    destination: 'الصندوق الرئيسي - ${account.name}',
  );
  if (amount == null) return;
  try {
    await repository.transferTreasuryWallet(
      accountId: account.id,
      treasuryId: treasury.id,
      amount: amount,
      toWallet: false,
    );
    showSuccess('تم الترحيل إلى الصندوق الرئيسي');
  } catch (error) {
    showFailure(error);
  }
}
