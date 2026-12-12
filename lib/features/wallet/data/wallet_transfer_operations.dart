part of '../../../data/app_repository.dart';

extension _WalletTransferData on AppRepository {
  Future<void> transferTreasuryWallet({
    required String accountId,
    required String treasuryId,
    required double amount,
    required bool toWallet,
    String? operationId,
  }) async {
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('أدخل مبلغًا صحيحًا أكبر من صفر');
    }
    if (operationId != null &&
        !RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(operationId)) {
      throw ArgumentError('معرّف التحويل غير صالح');
    }
    final pendingKey = uid;
    if (!_pendingTransfers.add(pendingKey)) {
      throw StateError('هناك عملية ترحيل قيد التأكيد، انتظر اكتمالها');
    }
    try {
      final proposal = TransferIntent(operationId ?? accounts.doc().id,
          accountId, treasuryId, amount, toWallet);
      final wallet =
          users.doc(pendingKey).collection('wallets').doc('personal');
      Future<bool> postedOnServer(TransferIntent attempt) async {
        const server = GetOptions(source: Source.server);
        final marker = await wallet
            .collection('balance_entries')
            .doc('xfer2_posted_${attempt.id}')
            .get(server);
        if (!marker.exists) return false;
        final operation = accounts
            .doc(attempt.account)
            .collection('operations')
            .doc(attempt.id);
        if (!(marker.data()?['references'] is List &&
            (marker.data()!['references'] as List).contains(operation.path))) {
          throw TransferConflict();
        }
        final receipt = await operation.get(server);
        _verifyTransferReceipt(
            marker, operation, receipt.data(), attempt, pendingKey);
        return true;
      }

      // Reject conflicting reuse of a completed explicit ID before it can
      // occupy the pending slot and prevent the next legitimate transfer.
      final alreadyPosted =
          operationId != null && await postedOnServer(proposal);
      final intent = await _transferIntents.reserve(pendingKey, proposal,
          explicitId: operationId != null);
      if (currentUser?.uid != pendingKey) throw StateError('تغيرت الجلسة');
      try {
        final treasury =
            accounts.doc(accountId).collection('treasuries').doc(treasuryId);
        final walletEntry = wallet.collection('transactions').doc(intent.id);
        final operation =
            accounts.doc(accountId).collection('operations').doc(intent.id);
        if (alreadyPosted || await postedOnServer(intent)) {
          await _transferIntents.finish(pendingKey, intent.id);
          return;
        }
        if (currentUser?.uid != pendingKey) throw StateError('تغيرت الجلسة');
        await _ensureWalletDataVersion();
        if (currentUser?.uid != pendingKey) throw StateError('تغيرت الجلسة');
        await _runWalletMovement('transferTreasuryWallet', (transaction) async {
          final marker = await transaction.get(wallet
              .collection('balance_entries')
              .doc('xfer2_posted_${intent.id}'));
          if (marker.exists) {
            _verifyTransferReceipt(marker, operation,
                (await transaction.get(operation)).data(), intent, pendingKey);
            return;
          }
          transaction.transferLedgerId = 'xfer2_posted_${intent.id}';
          final treasuryDoc = await transaction.get(treasury);
          final walletDoc = await transaction.get(wallet);
          if (!treasuryDoc.exists || treasuryDoc.data()?['ownerUid'] != uid) {
            throw _TransferOwnershipError();
          }
          final treasuryBalance = numberFrom(treasuryDoc.data()?['balance']);
          final walletBalance = numberFrom(walletDoc.data()?['balance']);
          if (toWallet && treasuryBalance < amount) {
            throw _TransferFundsError('رصيد الصندوق غير كافٍ');
          }
          if (!toWallet && walletBalance < amount) {
            throw _TransferFundsError('رصيد المحفظة غير كافٍ');
          }
          transaction.update(wallet,
              {'balance': walletBalance + (toWallet ? amount : -amount)});
          transaction.update(treasury, {
            'balance': treasuryBalance + (toWallet ? -amount : amount),
          });
          transaction.set(operation, {
            'operationId': intent.id,
            'transferVersion': 2,
            'status': 'posted',
            'accountId': accountId,
            'treasuryId': treasuryId,
            'direction': intent.direction,
            'createdAt': FieldValue.serverTimestamp(),
            'title': toWallet ? 'تحويل إلى المحفظة' : 'تحويل إلى الصندوق',
            'amount': amount,
            'type': 'transfer',
            'source': 'المحفظة والصندوق',
            'createdByUid': uid,
            'date': FieldValue.serverTimestamp(),
          });
          transaction.set(walletEntry, {
            'transferVersion': 2,
            'title': toWallet ? 'ترحيل من الصندوق' : 'ترحيل إلى الصندوق',
            'amount': amount,
            'type':
                toWallet ? 'transfer_from_treasury' : 'transfer_to_treasury',
            'source': 'الصندوق الرئيسي',
            'accountId': accountId,
            'treasuryId': treasuryId,
            'relatedOperationId': operation.id,
            'date': FieldValue.serverTimestamp(),
            'createdAt': FieldValue.serverTimestamp(),
          });
        });
      } catch (error) {
        if (error is _TransferFundsError || error is _TransferOwnershipError) {
          await _transferIntents.finish(pendingKey, intent.id);
        }
        rethrow;
      }
      await _transferIntents.finish(pendingKey, intent.id);
    } finally {
      _pendingTransfers.remove(pendingKey);
    }
  }

  Stream<List<WalletTransactionRecord>> watchWalletTransactions() async* {
    if (currentUser == null) {
      yield const [];
      return;
    }
    await _ensureWalletDataVersion();
    final wallet = users.doc(uid).collection('wallets').doc('personal');
    await for (final snapshot
        in wallet.collection('transactions').snapshots()) {
      yield sortWalletTransactionsByCreationNewest(
        snapshot.docs.map(WalletTransactionMapper.fromDoc),
      );
    }
  }

  Future<void> deleteWalletTransaction(
      WalletTransactionRecord requestedEntry) async {
    final wallet = users.doc(uid).collection('wallets').doc('personal');
    final entryRef = wallet.collection('transactions').doc(requestedEntry.id);
    await _runWalletMovement('deleteWalletTransaction', (transaction) async {
      final persisted = await transaction.get(entryRef);
      if (!persisted.exists) {
        if (requestedEntry.type.startsWith('transfer_') &&
            !requestedEntry.isSavingsTransfer) {
          final proof = (await transaction.get(wallet
                  .collection('balance_entries')
                  .doc('xfer2_reversed_${entryRef.id}')))
              .data();
          if (proof?['sourceId'] != entryRef.id ||
              proof?['operation'] != 'deleteWalletTransaction' ||
              proof?['actorUid'] != uid) {
            throw LegacyTransferNotSafelyReversible();
          }
        }
        return;
      }
      final raw = persisted.data()!;
      if (['transfer_from_treasury', 'transfer_to_treasury']
          .contains(raw['type'])) {
        if (['accountId', 'treasuryId', 'relatedOperationId']
                .any((key) => raw[key] is! String) ||
            raw['amount'] is! num ||
            !(raw['amount'] as num).isFinite ||
            (raw['amount'] as num) <= 0) {
          throw LegacyTransferNotSafelyReversible();
        }
      }
      final entry = WalletTransactionMapper.fromDoc(persisted);
      if (entry.isSavingsTransfer || entry.isExpense) {
        throw StateError('احذف هذه الحركة من مصدرها المرتبط');
      }
      if (!entry.amount.isFinite ||
          entry.amount <= 0 ||
          !['deposit', 'transfer_from_treasury', 'transfer_to_treasury']
              .contains(entry.type)) {
        throw StateError('تعذر التحقق من بيانات الحركة');
      }
      final walletDoc = await transaction.get(wallet);
      final walletBalance = numberFrom(walletDoc.data()?['balance']);
      final isTransfer = entry.type != 'deposit';
      DocumentReference<Map<String, dynamic>>? treasury;
      double treasuryBalance = 0;
      if (isTransfer) {
        final keyed = raw['transferVersion'] == 2;
        final refs = [
          entry.accountId,
          entry.treasuryId,
          entry.relatedOperationId
        ];
        if (refs.any(
                (id) => id == null || !RegExp(r'^[^/]{1,128}$').hasMatch(id)) ||
            !RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(entry.id) ||
            (keyed && entry.relatedOperationId != entry.id) ||
            (raw['amount'] is! num)) {
          throw LegacyTransferNotSafelyReversible();
        }
        final operation = accounts
            .doc(entry.accountId)
            .collection('operations')
            .doc(entry.relatedOperationId);
        final receipt = (await transaction.get(operation)).data();
        if (receipt == null ||
            receipt['type'] != 'transfer' ||
            receipt['createdByUid'] != uid ||
            receipt['amount'] != entry.amount ||
            (keyed
                ? (receipt['transferVersion'] != 2 ||
                    receipt['status'] != 'posted' ||
                    receipt['operationId'] != entry.id ||
                    receipt['direction'] != entry.type ||
                    receipt['accountId'] != entry.accountId ||
                    receipt['treasuryId'] != entry.treasuryId)
                : (receipt.containsKey('status') ||
                    receipt.containsKey('legacyMovementId') ||
                    receipt['transferVersion'] == 2))) {
          throw LegacyTransferNotSafelyReversible();
        }
        transaction.transferLedgerId = 'xfer2_reversed_${entry.id}';
        transaction.update(operation, {
          'status': 'reversed',
          'reversedAt': FieldValue.serverTimestamp(),
          if (!keyed) 'legacyMovementId': entry.id
        });
        treasury = accounts
            .doc(entry.accountId)
            .collection('treasuries')
            .doc(entry.treasuryId);
        final treasuryDoc = await transaction.get(treasury);
        if (!treasuryDoc.exists || treasuryDoc.data()?['ownerUid'] != uid) {
          throw StateError('لا يمكنك تعديل حركة صندوق لا تملكه');
        }
        treasuryBalance = numberFrom(treasuryDoc.data()?['balance']);
      }
      final walletDelta =
          entry.type == 'transfer_to_treasury' ? entry.amount : -entry.amount;
      final treasuryDelta = -walletDelta;
      if (walletBalance + walletDelta < 0 ||
          (isTransfer && treasuryBalance + treasuryDelta < 0)) {
        throw StateError('الرصيد الحالي غير كافٍ لعكس هذه الحركة');
      }
      transaction.update(wallet, {'balance': walletBalance + walletDelta});
      if (treasury != null) {
        transaction
            .update(treasury, {'balance': treasuryBalance + treasuryDelta});
      }
      transaction.delete(entryRef);
    });
  }
}
