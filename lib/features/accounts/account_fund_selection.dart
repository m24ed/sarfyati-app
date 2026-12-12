import '../../core/models/domain_models.dart';

/// The fund follows the selected active account, with the newest active
/// account as the fallback. The directory supplies the display order.
FinancialAccount? selectAccountForFund(
    Iterable<FinancialAccount> accounts, String? selectedId) {
  FinancialAccount? firstActive;
  for (final account in accounts) {
    if (account.archived) continue;
    firstActive ??= account;
    if (account.id == selectedId) return account;
  }
  return firstActive;
}
