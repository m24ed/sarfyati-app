class WalletExpenseDraft {
  const WalletExpenseDraft({
    required this.name,
    required this.unitPrice,
    required this.quantity,
    required this.date,
  });
  final String name;
  final double unitPrice;
  final double quantity;
  final DateTime date;
}
