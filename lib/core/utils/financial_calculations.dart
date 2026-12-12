import '../models/domain_models.dart';

double calculateFundSummary({
  required double receivedAdvancesTotal,
  required double expensesTotal,
}) =>
    receivedAdvancesTotal - expensesTotal;

double calculateAccountExpensesTotal(Iterable<ExpenseListRecord> lists) => lists
    .where((list) => list.kind == ListKind.regular)
    .fold<double>(0, (total, list) => total + list.total);

double calculateClientRemainingBalance({
  required double advancesTotal,
  required double attributedExpensesTotal,
}) =>
    advancesTotal - attributedExpensesTotal;

double calculateClientVisibleListTotal({
  required Iterable<ExpenseRecord> visibleExpenses,
}) =>
    visibleExpenses.fold<double>(0, (total, item) => total + item.total);

double calculateExpensesTotal(Iterable<ExpenseRecord> expenses) =>
    expenses.fold<double>(0, (total, expense) => total + expense.total);

Map<String, double> calculateUnsettledTreasuryRefunds(
  Iterable<ExpenseRecord> expenses,
) {
  final refunds = <String, double>{};
  for (final expense in expenses) {
    final treasuryId = expense.treasuryId;
    if (expense.settled || treasuryId == null || treasuryId.isEmpty) continue;
    refunds[treasuryId] = (refunds[treasuryId] ?? 0) + expense.total;
  }
  return refunds;
}
