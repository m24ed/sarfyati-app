part of 'app_repository.dart';

/// A balance delta is resolved against a fresh transactional snapshot. It must
/// never be passed directly to the Firestore SDK.
class _BalanceDelta {
  const _BalanceDelta(this.amount);
  final num amount;
}

bool _isBalanceRoot(String path) =>
    RegExp(r'^accounts/[^/]+/treasuries/[^/]+$').hasMatch(path) ||
    RegExp(r'^users/[^/]+/wallets/[^/]+$').hasMatch(path);

class _LedgerWrite {
  _LedgerWrite(this.reference, this.data, this.options, this.kind);
  final DocumentReference<Map<String, dynamic>> reference;
  final Map<String, dynamic>? data;
  final SetOptions? options;
  final String kind;
  void apply(Transaction tx) {
    switch (kind) {
      case 'delete':
        tx.delete(reference);
      case 'set':
        tx.set(reference, data!, options);
      default:
        tx.update(reference, data!);
    }
  }
}

/// Delay writes until all balance snapshots have been read. This keeps the
/// business operation and its immutable balance entries in one transaction.
class _LedgerTransaction {
  _LedgerTransaction(this.transaction, this.actor, this.operation);
  final Transaction transaction;
  final String actor;
  final String operation;
  String? transferLedgerId;
  final List<_LedgerWrite> writes = [];
  final Map<String, Future<DocumentSnapshot<Map<String, dynamic>>>> _reads = {};

  /// Firestore transactions always read from the server. Reusing a snapshot
  /// within the same attempt avoids another network round trip and still
  /// preserves the transaction's consistency guarantees.
  Future<DocumentSnapshot<Map<String, dynamic>>> get(
          DocumentReference<Map<String, dynamic>> ref) =>
      _reads.putIfAbsent(ref.path, () => transaction.get(ref));
  void update(DocumentReference<Map<String, dynamic>> ref,
          Map<String, dynamic> data) =>
      writes.add(_LedgerWrite(ref, Map.of(data), null, 'update'));
  void set(DocumentReference<Map<String, dynamic>> ref,
          Map<String, dynamic> data,
          [SetOptions? options]) =>
      writes.add(_LedgerWrite(ref, Map.of(data), options, 'set'));
  void delete(DocumentReference<Map<String, dynamic>> ref) =>
      writes.add(_LedgerWrite(ref, null, null, 'delete'));

  Future<void> flush() async {
    final changes = <String, List<_LedgerWrite>>{};
    for (final write in writes) {
      if (_isBalanceRoot(write.reference.path) &&
          write.data?.containsKey('balance') == true) {
        changes.putIfAbsent(write.reference.path, () => []).add(write);
      }
    }
    final entries = <_LedgerWrite>[];
    for (final group in changes.values) {
      final ref = group.first.reference;
      final current = await get(ref);
      if (current.data()?['summarySettled'] == true) {
        throw Exception('صندوق الحساب مقفل');
      }
      final previous = numberFrom(current.data()?['balance']);
      var next = previous;
      for (final write in group) {
        final value = write.data!['balance'];
        if (value is _BalanceDelta) {
          next += value.amount;
        } else if (value is num) {
          next = value.toDouble();
        } else {
          throw StateError('تغيير رصيد غير مسجل');
        }
        write.data!['balance'] = next;
      }
      final allowOverdraft = ref.path.startsWith('accounts/') &&
          (['addExpense','updateExpense'].contains(operation) || next >= previous);
      if (!previous.isFinite ||
          !next.isFinite ||
          next < (allowOverdraft ? -1000000000000 : 0) ||
          next > 1000000000000) {
        throw StateError('الرصيد الناتج غير صالح أو غير كافٍ');
      }
      if (next == previous) continue;
      final revision =
          (current.data()?['balanceRevision'] as num? ?? 0).toInt() + 1;
      final entry = ref.collection('balance_entries').doc(transferLedgerId);
      group.last.data!.addAll(
          {'balanceRevision': revision, 'lastBalanceEntryId': entry.id});
      final references = writes
          .map((w) => w.reference.path)
          .where((p) => !_isBalanceRoot(p))
          .toSet()
          .toList();
      final source = _sourceFor(ref);
      entries.add(_LedgerWrite(
          entry,
          {
            'actorUid': actor,
            'previousBalance': previous,
            'balance': next,
            'delta': next - previous,
            'revision': revision,
            'operation': operation,
            'references': references,
            ...source,
            'createdAt': FieldValue.serverTimestamp(),
          },
          null,
          'set'));
    }
    if (writes.length + entries.length > 450) {
      throw StateError('العملية كبيرة؛ احذف العناصر على دفعات أصغر');
    }
    for (final write in [...writes, ...entries]) {
      write.apply(transaction);
    }
  }

  Map<String, dynamic> _sourceFor(
      DocumentReference<Map<String, dynamic>> root) {
    final rootParts = root.path.split('/');
    final candidates = writes.where((w) {
      final parts = w.reference.path.split('/');
      if (operation == 'closeAccountFund') {
        return parts.length == 4 && parts[0] == 'accounts' &&
            parts[1] == rootParts[1] && parts[2] == 'advances';
      }
      if ([
        'addExpense',
        'updateExpense',
        'deleteExpense',
        'settlePrivateExpense',
        'addWalletExpense',
        'updateWalletExpense',
        'deleteWalletExpense'
      ].contains(operation)) {
        return parts[parts.length - 2] == 'expenses';
      }
      if ([
        'addAdvance',
        'addReceivedAdvance',
        'updateAdvance',
        'deleteAdvance',
        '_creditLinkedAdvances'
      ].contains(operation)) {
        return parts[parts.length - 2] == 'advances';
      }
      if (operation == 'addTreasuryMoney') {
        return parts[parts.length - 2] == 'operations';
      }
      if (operation == 'addSavingsContribution') {
        return parts[parts.length - 2] == 'contributions';
      }
      if ([
        'resetWalletBalance',
        'addWalletMoney',
        'transferTreasuryWallet',
        'deleteWalletTransaction'
      ].contains(operation)) {
        return parts.length == 6 &&
            parts[0] == 'users' &&
            parts[4] == 'transactions';
      }
      return false;
    }).toList();
    if (candidates.length != 1) {
      throw StateError('تعذر تحديد مصدر القيد المالي');
    }
    final source = candidates.single.reference;
    final parts = source.path.split('/');
    final kind = parts[parts.length - 2] == 'expenses'
        ? (parts[0] == 'accounts' ? 'accountExpense' : 'walletExpense')
        : parts[parts.length - 2] == 'advances'
            ? 'advance'
            : parts[parts.length - 2] == 'contributions'
                ? 'savings'
                : parts[0] == 'accounts'
                    ? 'treasuryDeposit'
                    : 'walletTransaction';
    return {
      'sourceType': kind,
      'sourceId': source.id,
      'accountId': rootParts[0] == 'accounts' ? rootParts[1] : '',
      'treasuryId': rootParts[0] == 'accounts' ? rootParts[3] : '',
      'sourceUid': parts[0] == 'users' ? parts[1] : actor,
      'jarId': kind == 'savings' ? parts[1] : '',
    };
  }
}

class _LedgerBatch {
  _LedgerBatch(this.repository, this.operation);
  final AppRepository repository;
  final String operation;
  final List<_LedgerWrite> writes = [];
  bool committed = false;
  void update(DocumentReference<Map<String, dynamic>> ref,
          Map<String, dynamic> data) =>
      writes.add(_LedgerWrite(ref, Map.of(data), null, 'update'));
  void set(DocumentReference<Map<String, dynamic>> ref,
          Map<String, dynamic> data,
          [SetOptions? options]) =>
      writes.add(_LedgerWrite(ref, Map.of(data), options, 'set'));
  void delete(DocumentReference<Map<String, dynamic>> ref) =>
      writes.add(_LedgerWrite(ref, null, null, 'delete'));
  Future<void> commit() async {
    if (committed) throw StateError('تم إرسال العملية مسبقاً');
    committed = true;
    await repository._runFinancialTransaction(operation, (tx) async {
      // Each retry gets fresh maps; flush mutates balance transforms into values.
      tx.writes.addAll(writes.map((w) => _LedgerWrite(w.reference,
          w.data == null ? null : Map.of(w.data!), w.options, w.kind)));
    });
  }
}

extension _FinancialLedgerRepository on AppRepository {
  /// The Web SDK may replace a Dart callback error with a JavaScript error.
  /// Preserve the last attempt's local decision, but propagate commit failures.
  Future<void> _runWalletMovement(String name, Future<void> Function(_LedgerTransaction) body) async {
    Object? localError;
    StackTrace? localStack;
    try {
      await _runFinancialTransaction(name,(tx) async {
        localError = null;
        localStack = null;
        try { await body(tx); } catch (error,stack) {
          localError = error;
          localStack = stack;
          rethrow;
        }
      });
    } catch (_) {
      if (localError != null) Error.throwWithStackTrace(localError!,localStack!);
      rethrow;
    }
  }

  Future<T> _runFinancialTransaction<T>(
      String operation, Future<T> Function(_LedgerTransaction) callback) {
    final actor = uid;
    return _db.runTransaction((transaction) async {
      if (currentUser?.uid != actor) {
        throw StateError('تغيرت الجلسة؛ أعد المحاولة');
      }
      final tx = _LedgerTransaction(transaction, actor, operation);
      final result = await callback(tx);
      await tx.flush();
      return result;
    });
  }

  _LedgerBatch _financialBatch(String operation) =>
      _LedgerBatch(this, operation);
}
