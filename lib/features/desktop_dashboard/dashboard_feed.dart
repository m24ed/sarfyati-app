import 'package:flutter/foundation.dart';
import 'package:rxdart/rxdart.dart';
import '../../core/models/domain_models.dart';
import '../../core/models/shared_savings.dart';
import '../../data/app_repository.dart';
import '../../data/operation_visibility.dart';
import 'dashboard_activity.dart';

class DashboardFeed {
  const DashboardFeed(this.repository);
  final AppRepository repository;

  Stream<DashboardSnapshot?> watch(AppUserProfile profile) async* {
    if (repository.currentUser?.uid != profile.uid) return;
    final stream = Rx.combineLatest6(
      _accounts(profile),
      repository.watchWalletBalance(),
      repository.watchWalletTransactions(),
      repository.watchDebts(),
      repository.watchInstallmentPlans(),
      _savings(profile.uid),
      (accounts, balance, wallet, debts, plans, jars) =>
          accounts == null || jars == null
              ? null
              : DashboardSnapshot(
                  accounts: accounts,
                  walletBalance: balance,
                  wallet: wallet,
                  debts: debts,
                  plans: plans,
                  jars: jars,
                  uid: profile.uid),
    );
    await for (final value in stream) {
      if (repository.currentUser?.uid != profile.uid) return;
      yield value;
    }
  }

  Stream<List<AccountActivity>?> _accounts(AppUserProfile profile) {
    final visible =
        repository.watchAccountDirectory(profile).shareReplay(maxSize: 1);
    // A balance or name edit should not restart a full-history listener.
    final history = visible
        .distinct((a, b) => listEquals(
              [for (final x in a) (x.id, x.ownerUid)],
              [for (final x in b) (x.id, x.ownerUid)],
            ))
        // Account documents can arrive in one burst. Start listeners with the
        // latest directory from that turn instead of repeatedly restarting them.
        .debounceTime(Duration.zero)
        .switchMap((accounts) {
      if (accounts.isEmpty) return Stream.value(<AccountActivity>[]);
      return Rx.combineLatestList(accounts.map((account) {
        final ref = repository.accounts.doc(account.id);
        final ops = ref.collection('operations');
        final query = account.ownerUid == profile.uid
            ? ops
            : ops.where('createdByUid', isEqualTo: profile.uid);
        return Rx.combineLatest2(
          query.snapshots(),
          ref
              .collection('treasuries')
              .where('ownerUid', isEqualTo: profile.uid)
              .snapshots(),
          (operations, funds) => (
            account: account,
            operations: operations.docs
                .where((d) => isVisibleOperation(d.data()))
                .map(MoneyOperation.fromDoc)
                .toList(),
            fund: funds.docs
                .map(TreasuryRecordMapper.fromDoc)
                .fold(0.0, (sum, t) => sum + t.balance)
          ),
        );
      })).cast<List<AccountActivity>?>().startWith(null);
    });
    return Rx.combineLatest2(visible, history, (accounts, groups) {
      if (groups == null || accounts.length != groups.length) return null;
      final byId = {for (final g in groups) g.account.id: g};
      final result = <AccountActivity>[];
      for (final account in accounts) {
        final group = byId[account.id];
        if (group == null || group.account.ownerUid != account.ownerUid) {
          return null;
        }
        result.add(
            (account: account, fund: group.fund, operations: group.operations));
      }
      return result;
    });
  }

  Stream<List<JarActivity>?> _savings(String uid) {
    final user = repository.currentUser!;
    final email = user.emailVerified ? user.email?.trim() : null;
    final joined = email == null || email.isEmpty
        ? Stream.value(<SharedSavings>[])
        : repository.watchJoinedSavings(email);
    return Rx.combineLatest2(
        repository.watchOwnedSavings(uid),
        joined,
        (owned, shared) => {
              for (final j in [...owned, ...shared]) j.id: j
            }.values.toList()).switchMap((jars) {
      if (jars.isEmpty) return Stream.value(<JarActivity>[]);
      return Rx.combineLatestList(jars.map((jar) => repository
              .watchSavingsContributions(jar.id)
              .map(
                  (contributions) => (jar: jar, contributions: contributions))))
          .cast<List<JarActivity>?>()
          .startWith(null);
    });
  }
}
