import '../../core/models/domain_models.dart';
import '../../core/models/financial_commitment_models.dart';
import '../../core/models/shared_savings.dart';

enum ActivityKind {
  incoming('وارد'),
  outgoing('صادر'),
  transfer('تحويل'),
  saving('ادخار'),
  commitment('التزام'),
  payment('تسديد'),
  other('أخرى');

  const ActivityKind(this.label);
  final String label;
}

class ActivityEntry {
  const ActivityEntry(this.id, this.title, this.source, this.scope,
      this.scopeName, this.kind, this.amount, this.date);
  final String id, title, source, scope, scopeName;
  final ActivityKind kind;
  final double amount;
  final DateTime date;
}

typedef AccountActivity = ({
  FinancialAccount account,
  double fund,
  List<MoneyOperation> operations
});
typedef JarActivity = ({
  SharedSavings jar,
  List<SavingsContribution> contributions
});

class DashboardSnapshot {
  DashboardSnapshot({
    required this.accounts,
    required this.walletBalance,
    required List<WalletTransactionRecord> wallet,
    required this.debts,
    required this.plans,
    required this.jars,
    required this.uid,
  }) {
    final transferIds = <(String, String)>{};
    for (final group in accounts) {
      final account = group.account;
      for (final op in group.operations) {
        final kind = switch (op.type) {
          'credit' => ActivityKind.incoming,
          'expense' || 'debit' => ActivityKind.outgoing,
          'transfer' => ActivityKind.transfer,
          _ => ActivityKind.other
        };
        if (kind == ActivityKind.transfer) transferIds.add((account.id, op.id));
        entries.add(ActivityEntry(
            'a/${account.id}/${op.id}',
            op.title,
            op.source,
            'a/${account.id}',
            account.name,
            kind,
            op.amount,
            op.date));
      }
    }
    final linkedSavings = <String>{};
    for (final group in jars) {
      for (final contribution in group.contributions) {
        if (contribution.fundingOwnerUid == uid &&
            contribution.walletTransactionId != null) {
          linkedSavings.add(contribution.walletTransactionId!);
        }
        entries.add(ActivityEntry(
            's/${group.jar.id}/${contribution.id}',
            group.jar.title,
            contribution.participantName,
            'savings',
            'الحصالات',
            ActivityKind.saving,
            contribution.amountMinor / 100,
            contribution.date));
      }
    }
    for (final tx in wallet) {
      final kind = switch (tx.type) {
        'deposit' => ActivityKind.incoming,
        'expense' => ActivityKind.outgoing,
        'transfer_to_treasury' ||
        'transfer_from_treasury' =>
          ActivityKind.transfer,
        'transfer_to_savings' || 'refund_from_savings' => ActivityKind.saving,
        _ => ActivityKind.other
      };
      final entry = ActivityEntry('w/${tx.id}', tx.title, tx.source, 'wallet',
          'المحفظة', kind, tx.amount, tx.date);
      walletEntries.add(entry);
      if (kind == ActivityKind.transfer &&
          transferIds.contains((tx.accountId, tx.relatedOperationId))) {
        continue;
      }
      if (tx.isSavingsTransfer && linkedSavings.contains(tx.id)) continue;
      entries.add(entry);
    }

    void addCommitment(String key, String title, String source, double amount,
        DateTime date, List<CommitmentPayment> payments) {
      entries.add(ActivityEntry(key, title, source, 'commitments', 'الالتزامات',
          ActivityKind.commitment, amount, date));
      for (final p in payments) {
        entries.add(ActivityEntry(
            '$key/${p.id}',
            'تسديد $title',
            source,
            'commitments',
            'الالتزامات',
            ActivityKind.payment,
            p.amount,
            p.date));
      }
    }

    for (final d in debts) {
      addCommitment(
          'd/${d.id}',
          d.partyName,
          d.isAdvance
              ? 'سلفة'
              : d.direction == DebtDirection.iOwe
                  ? 'دين عليّ'
                  : 'دين لي',
          d.amount,
          d.startDate,
          d.payments);
    }
    for (final p in plans) {
      addCommitment('p/${p.id}', p.itemName, p.merchantName, p.totalAmount,
          p.startDate, p.payments);
    }
    int compare(ActivityEntry a, ActivityEntry b) {
      final order = b.date.compareTo(a.date);
      return order == 0 ? a.id.compareTo(b.id) : order;
    }

    entries.sort(compare);
    walletEntries.sort(compare);
  }
  final List<AccountActivity> accounts;
  final String uid;
  final List<DebtRecord> debts;
  final List<InstallmentPlanRecord> plans;
  final List<JarActivity> jars;
  final double walletBalance;
  final entries = <ActivityEntry>[];
  final walletEntries = <ActivityEntry>[];
  double get owed => debts
      .where((d) => d.direction == DebtDirection.iOwe)
      .fold(0.0, (n, d) => n + d.remainingAmount);
  double get receivable => debts
      .where((d) => d.direction == DebtDirection.owedToMe)
      .fold(0.0, (n, d) => n + d.remainingAmount);
  double get installments => plans.fold(0.0, (n, p) => n + p.remainingAmount);
  double get savings =>
      jars.fold(0.0, (n, j) => n + savingsTotal(j.contributions) / 100);
}
