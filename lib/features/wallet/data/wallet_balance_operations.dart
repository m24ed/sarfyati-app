part of '../../../data/app_repository.dart';

extension _WalletBalanceData on AppRepository {
  Stream<double> watchWalletBalance() async* {
    if (currentUser == null) {
      yield 0;
      return;
    }
    final legacyBalanceWasReset = await _ensureWalletDataVersion();
    final cacheKey = _sessionCacheKey('wallet:$uid');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (!legacyBalanceWasReset && cached.isNotEmpty) {
      yield numberFrom(cached.first['balance']);
    }
    await for (final doc
        in users.doc(uid).collection('wallets').doc('personal').snapshots()) {
      if (!_ownsCacheKey(cacheKey)) return;
      final data = doc.data() ?? const <String, dynamic>{'balance': 0};
      await _local.replaceCollection(cacheKey, [
        <String, dynamic>{'_id': 'personal', ...data},
      ]);
      if (!_ownsCacheKey(cacheKey)) return;
      yield numberFrom(data['balance']);
    }
  }

  Future<void> resetWalletBalance() async {
    await _ensureWalletDataVersion();
    final wallet = users.doc(uid).collection('wallets').doc('personal');
    final entry = wallet.collection('transactions').doc();
    await _runWalletMovement('resetWalletBalance', (transaction) async {
      final balance =
          numberFrom((await transaction.get(wallet)).data()?['balance']);
      if (balance == 0) return;
      transaction.update(wallet, {'balance': _BalanceDelta(-balance)});
      transaction.set(entry, {
        'type': 'balance_reset',
        'title': 'تصفير رصيد المحفظة',
        'source': 'تسوية الرصيد',
        'amount': balance,
        'date': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> addWalletMoney({
    required double amount,
    required String source,
    required DateTime date,
  }) async {
    if (!amount.isFinite || amount <= 0) throw Exception('أدخل مبلغًا صحيحًا');
    await _ensureWalletDataVersion();
    final wallet = users.doc(uid).collection('wallets').doc('personal');
    final entry = wallet.collection('transactions').doc();
    final batch = _financialBatch('addWalletMoney')
      ..set(
        wallet,
        {
          'balance': _BalanceDelta(amount),
          'lastSource': source.trim(),
          'lastTransactionDate': Timestamp.fromDate(date),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      )
      ..set(entry, {
        'title': 'إضافة إلى المحفظة',
        'amount': amount,
        'type': 'deposit',
        'source': source.trim(),
        'date': Timestamp.fromDate(date),
        'createdAt': FieldValue.serverTimestamp(),
      });
    await batch.commit();
  }
}
