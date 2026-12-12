import 'package:flutter/foundation.dart';
import 'package:rxdart/rxdart.dart';

import '../models/domain_models.dart';

typedef FundEntry = ({String accountId, MoneyOperation advance});

class SharedFund {
  SharedFund(List<FundEntry> entries, {this.balance})
      : incoming = List.unmodifiable(entries),
        received =
            entries.fold<double>(0, (sum, entry) => sum + entry.advance.amount);

  final List<FundEntry> incoming;
  final double? balance;
  final double received;
  double get total => received;
}

Stream<SharedFund> watchAccountFund(
        FinancialAccount account,
        Stream<List<TreasuryRecord>> balances,
        Stream<List<MoneyOperation>> Function(String) watchIncoming) =>
    Rx.combineLatest2(
        watchIncoming(account.id),
        balances,
        (items, funds) => SharedFund([
              for (final item in items) (accountId: account.id, advance: item),
            ], balance: funds.length == 1 ? funds.single.balance : null));

/// Desktop still uses the combined overview.
Stream<SharedFund> watchSharedFund(
  Stream<List<FinancialAccount>> directory,
  Stream<List<MoneyOperation>> Function(String) watchIncoming,
) =>
    directory
        .map((accounts) => accounts.map((a) => a.id).toSet().toList()..sort())
        .distinct(listEquals)
        .switchMap((ids) {
      if (ids.isEmpty) return Stream.value(SharedFund([]));
      return Rx.combineLatestList(ids.map((id) => watchIncoming(id).map(
            (items) => [
              for (final item in items) (accountId: id, advance: item),
            ],
          ))).map((groups) {
        final entries = groups.expand((group) => group).toList()
          ..sort((a, b) => b.advance.date.compareTo(a.advance.date));
        return SharedFund(entries);
      });
    });
