part of '../../../data/app_repository.dart';

enum FundDisposition { reset, transfer, keep }

class FundClosureStore {
  const FundClosureStore(this.repository);
  final AppRepository repository;

  Future<DocumentReference<Map<String, dynamic>>> _treasury(
      String accountId, String uid) async {
    final docs = await repository.accounts
        .doc(accountId)
        .collection('treasuries')
        .where('ownerUid', isEqualTo: uid)
        .limit(2)
        .get(const GetOptions(source: Source.server));
    if (docs.docs.length != 1) {
      throw Exception('يجب تحديد صندوق واحد لمنشئ كل حساب قبل الإغلاق');
    }
    return docs.docs.single.reference;
  }

  Future<void> apply({
    required String accountId,
    required double expectedBalance,
    required ({double received, double expenses})? summary,
    required FundDisposition disposition,
    String? destinationId,
  }) async {
    final uid = repository.uid;
    final transferring = disposition == FundDisposition.transfer;
    if (!expectedBalance.isFinite ||
        (summary == null && disposition == FundDisposition.keep) ||
        (summary != null &&
            (!summary.received.isFinite ||
                !summary.expenses.isFinite ||
                summary.received < 0 ||
                summary.expenses < 0)) ||
        transferring != (destinationId != null) ||
        destinationId == accountId ||
        (expectedBalance <= 0 && disposition != FundDisposition.keep)) {
      throw Exception('تحقق من المبلغ والحساب المستلم');
    }
    final source = repository.accounts.doc(accountId);
    final target =
        destinationId == null ? null : repository.accounts.doc(destinationId);
    final from = await _treasury(accountId, uid);
    if (summary != null) {
      final receipts = await source
          .collection('advances')
          .where('clientUid', isEqualTo: uid)
          .get(const GetOptions(source: Source.server));
      final received = receipts.docs.fold<double>(
          0, (total, doc) => total + numberFrom(doc.data()['amount']));
      if ((received - summary.received).abs() > 0.000001) {
        throw Exception('تغيّر الوارد، حدّث الخلاصة قبل اعتمادها');
      }
    }
    final to =
        destinationId == null ? null : await _treasury(destinationId, uid);
    final closureId = source.collection('operations').doc().id;
    await repository._runFinancialTransaction('closeAccountFund', (tx) async {
      if (tx.actor != uid) throw Exception('تغيّرت الجلسة');
      final account = (await tx.get(source)).data();
      final fund = (await tx.get(from)).data();
      if (account == null ||
          account['ownerUid'] != uid ||
          (account['summaryClosed'] == true) != (summary == null) ||
          account['archived'] == true ||
          fund?['ownerUid'] != uid ||
          fund?['summarySettled'] == true) {
        throw Exception('تأكد من ملكية الحساب وحالة إغلاق الصندوق');
      }
      if (summary != null &&
          numberFrom(account['totalExpenses']) != summary.expenses) {
        throw Exception('تغيّرت المصاريف، حدّث الخلاصة');
      }
      final balance = numberFrom(fund?['balance']);
      if (balance != expectedBalance) {
        throw Exception('تغيّر رصيد الصندوق، راجع المبلغ وأعد المحاولة');
      }
      final destination = target == null ? null : (await tx.get(target)).data();
      if (target != null && to != null) {
        final destinationFund = (await tx.get(to)).data();
        if (destination == null ||
            destination['ownerUid'] != uid ||
            destination['summaryClosed'] == true ||
            destination['archived'] == true ||
            destinationFund?['ownerUid'] != uid ||
            destinationFund?['summarySettled'] == true) {
          throw Exception('اختر حساباً آخر مفتوحاً تملكه');
        }
      }
      final now = FieldValue.serverTimestamp();
      tx.update(source, {
        if (summary != null) ...{
          'summaryClosed': true,
          'summaryClosedAt': now,
          'finalSummary': calculateFundSummary(
              receivedAdvancesTotal: summary.received,
              expensesTotal: summary.expenses),
          'summaryReceived': summary.received,
          'summaryExpenses': summary.expenses,
          'balanceAtClosure': balance,
        },
        'updatedAt': now,
        'fundDispositionAt': now,
        'fundDispositionAmount': balance,
        'fundDisposition': disposition.name,
        'fundClosureId': closureId,
        if (target != null) 'fundDestinationId': target.id,
        if (target != null) 'fundDestinationName': destination?['name'],
      });
      if (disposition == FundDisposition.keep) return;
      void movement(
          DocumentReference<Map<String, dynamic>> root,
          DocumentReference<Map<String, dynamic>> treasury,
          String title,
          bool incoming) {
        final advance = root.collection('advances').doc();
        final operation = root.collection('operations').doc(closureId);
        final transaction = treasury.collection('transactions').doc(closureId);
        final common = {
          'amount': balance,
          'date': now,
          'createdAt': now,
          'createdByUid': uid,
          'treasuryId': treasury.id,
          'fundClosureId': closureId,
          'fromAccountId': accountId,
          if (destinationId != null) 'toAccountId': destinationId,
        };
        tx.update(treasury, {
          'balance': _BalanceDelta(incoming ? balance : -balance),
          if (!incoming) 'summarySettled': true
        });
        tx.set(advance, {
          ...common,
          'operationId': operation.id,
          'transactionId': transaction.id,
          'direction': incoming ? 'received' : 'fund_closure',
          if (incoming) 'clientUid': uid,
          'personOrSource': title
        });
        final record = {
          ...common,
          'title': title,
          'source': title,
          'type': incoming ? 'credit' : 'debit',
          'category': transferring ? 'fund_transfer' : 'fund_reset'
        };
        tx.set(operation, record);
        tx.set(transaction, record);
      }

      movement(
          source,
          from,
          transferring
              ? 'ترحيل إلى ${destination?['name']}'
              : 'تصفير المتبقي في الصندوق',
          false);
      if (target != null && to != null) {
        movement(target, to, 'ترحيل من ${account['name']}', true);
      }
    });
  }
}
