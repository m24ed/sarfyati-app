part of '../../../data/app_repository.dart';

extension _WalletPurchaseData on AppRepository {
  Stream<List<ExpenseListRecord>> watchWalletLists({bool archived = false}) => users
          .doc(uid)
          .collection('wallets')
          .doc('personal')
          .collection('lists')
          .snapshots()
          .map(
        (snapshot) {
          final docs = snapshot.docs.where((doc) => (doc.data()['archived'] == true) == archived).toList()..sort((a, b) {
              final ao = a.data()['sortOrder'] as num?;
              final bo = b.data()['sortOrder'] as num?;
              if (ao != null || bo != null) {
                final order = (ao ?? -1).compareTo(bo ?? -1);
                if (order != 0) return order;
              }
              return ExpenseListRecordMapper.fromDoc(b)
                  .createdAt
                  .compareTo(ExpenseListRecordMapper.fromDoc(a).createdAt);
            });
          return docs.map(ExpenseListRecordMapper.fromDoc).toList();
        },
      );

  Future<String> createWalletList(String name) async {
    final ref = users
        .doc(uid)
        .collection('wallets')
        .doc('personal')
        .collection('lists')
        .doc();
    await _completeOfflineFirst(
      ref.set({
        'name': name.trim(),
        'kind': ListKind.regular.name,
        'createdByUid': uid,
        'total': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'lastActivityAt': Timestamp.now(),
      }),
      operation: 'create-wallet-list',
    );
    return ref.id;
  }

  Future<void> updateWalletListName({
    required String listId,
    required String name,
  }) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) throw Exception('أدخل اسم القائمة');
    final ref = users
        .doc(uid)
        .collection('wallets')
        .doc('personal')
        .collection('lists')
        .doc(listId);
    await _completeOfflineFirst(
      ref.update({
        'name': normalizedName,
      }),
      operation: 'update-wallet-list',
    );
  }

  Stream<List<ExpenseRecord>> watchWalletExpenses(String listId) => users
          .doc(uid)
          .collection('wallets')
          .doc('personal')
          .collection('expenses')
          .where('listId', isEqualTo: listId)
          .snapshots()
          .map(
        (snapshot) {
          final docs = [...snapshot.docs]..sort((a, b) {
              return ExpenseRecordMapper.fromDoc(b)
                  .addedAt
                  .compareTo(ExpenseRecordMapper.fromDoc(a).addedAt);
            });
          return docs.map(ExpenseRecordMapper.fromDoc).toList();
        },
      );

  Future<void> reorderWalletLists({
    required List<String> orderedIds,
  }) async {
    final collection = users
        .doc(uid)
        .collection('wallets')
        .doc('personal')
        .collection('lists');
    final batch = _db.batch();
    for (final item in orderedIds.indexed) {
      batch.update(collection.doc(item.$2), {'sortOrder': item.$1});
    }
    await _completeOfflineFirst(batch.commit(),
        operation: 'reorder-wallet-lists');
  }

  Future<void> updateWalletExpense({
    required ExpenseListRecord list,
    required ExpenseRecord expense,
    required String itemName,
    required double unitPrice,
    required double quantity,
    required DateTime date,
  }) async {
    if (!unitPrice.isFinite ||
        !quantity.isFinite ||
        unitPrice <= 0 ||
        quantity <= 0 ||
        !(unitPrice * quantity).isFinite) {
      throw ArgumentError('أدخل سعراً وكمية صالحين');
    }
    final total = unitPrice * quantity;
    if (itemName.trim().isEmpty || unitPrice <= 0 || quantity <= 0) {
      throw Exception('أدخل التفاصيل والسعر والعدد بصورة صحيحة');
    }
    final wallet = users.doc(uid).collection('wallets').doc('personal');
    final expenseRef = wallet.collection('expenses').doc(expense.id);
    await _runFinancialTransaction('updateWalletExpense', (batch) async {
      final currentList =
          await batch.get(wallet.collection('lists').doc(list.id));
      if (currentList.data()?['deleting'] == true) {
        throw StateError('القائمة قيد الحذف');
      }
      final stored = await batch.get(expenseRef);
      if (!stored.exists) throw Exception('لم يعد العنصر موجوداً');
      if (stored.data()?['listId'] != list.id) {
        throw StateError('تغيرت قائمة المصروف');
      }
      final delta = total - numberFrom(stored.data()?['total']);
      final balance = await batch.get(wallet);
      if (delta > 0 && numberFrom(balance.data()?['balance']) < delta) {
        throw Exception('رصيد المحفظة غير كافٍ لهذا التعديل');
      }
      batch.update(wallet, {'balance': _BalanceDelta(-delta)});
      batch.update(wallet.collection('lists').doc(list.id), {
        'total': FieldValue.increment(delta),
        'lastActivityAt': Timestamp.now(),
      });
      batch.update(expenseRef, {
        'itemName': itemName.trim(),
        'unitPrice': unitPrice,
        'quantity': quantity,
        'total': total,
        'date': Timestamp.fromDate(date),
      });
      final transactionId = stored.data()?['walletTransactionId'] as String?;
      if (transactionId != null) {
        batch.update(wallet.collection('transactions').doc(transactionId), {
          'title': 'شراء $itemName',
          'amount': total,
          'date': Timestamp.fromDate(date),
        });
      }
    });
  }

  Future<void> addWalletExpense({
    required ExpenseListRecord list,
    required String itemName,
    required double unitPrice,
    required double quantity,
    required DateTime date,
  }) async {
    await _ensureWalletDataVersion();
    if (!unitPrice.isFinite ||
        !quantity.isFinite ||
        unitPrice <= 0 ||
        quantity <= 0 ||
        !(unitPrice * quantity).isFinite) {
      throw ArgumentError('أدخل سعراً وكمية صالحين');
    }
    final total = unitPrice * quantity;
    if (total <= 0) throw Exception('أدخل مبلغًا صحيحًا');
    final wallet = users.doc(uid).collection('wallets').doc('personal');
    final listRef = wallet.collection('lists').doc(list.id);
    final expense = wallet.collection('expenses').doc();
    final entry = wallet.collection('transactions').doc();
    final actor = uid;
    await _runFinancialTransaction('addWalletExpense', (batch) async {
      final walletDoc = await batch.get(wallet);
      final currentList = await batch.get(listRef);
      if (currentList.data()?['deleting'] == true) {
        throw StateError('القائمة قيد الحذف');
      }
      if (!currentList.exists) {
        throw StateError('القائمة غير موجودة');
      }
      if (numberFrom(walletDoc.data()?['balance']) < total) {
        throw Exception('رصيد المحفظة غير كافٍ لإضافة هذا المصروف');
      }
      batch.update(wallet, {'balance': _BalanceDelta(-total)});
      batch.update(listRef, {
        'total': FieldValue.increment(total),
        'lastActivityAt': Timestamp.now(),
      });
      batch.set(expense, {
        'itemName': itemName.trim(),
        'unitPrice': unitPrice,
        'quantity': quantity,
        'total': total,
        'date': Timestamp.fromDate(date),
        'listId': list.id,
        'sublistId': '',
        'kind': ListKind.regular.name,
        'createdByUid': actor,
        'partySide': 'عليه',
        'settled': false,
        'walletTransactionId': entry.id,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(entry, {
        'title': 'شراء $itemName',
        'amount': total,
        'type': 'expense',
        'source': list.name,
        'listId': list.id,
        'expenseId': expense.id,
        'date': Timestamp.fromDate(date),
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> deleteWalletExpense({
    required ExpenseListRecord list,
    required ExpenseRecord expense,
  }) async {
    final wallet = users.doc(uid).collection('wallets').doc('personal');
    final expenseRef = wallet.collection('expenses').doc(expense.id);
    await _runFinancialTransaction('deleteWalletExpense', (batch) async {
      final storedExpense = await batch.get(expenseRef);
      if (!storedExpense.exists) return;
      final transactionId =
          storedExpense.data()?['walletTransactionId'] as String?;
      if (storedExpense.data()?['listId'] != list.id) {
        throw StateError('تغيرت قائمة المصروف');
      }
      final storedTotal = numberFrom(storedExpense.data()?['total']);
      batch.update(wallet, {'balance': _BalanceDelta(storedTotal)});
      batch.update(wallet.collection('lists').doc(list.id), {
        'total': FieldValue.increment(-storedTotal),
        'lastActivityAt': Timestamp.now(),
      });
      if (transactionId != null) {
        batch.delete(wallet.collection('transactions').doc(transactionId));
      }
      batch.delete(expenseRef);
    });
  }

  Future<void> deleteWalletList(ExpenseListRecord list) async {
    final wallet = users.doc(uid).collection('wallets').doc('personal');
    final ref = wallet.collection('lists').doc(list.id);
    if (!(await ref.get()).exists) return;
    await _runFinancialTransaction('lockWalletListDeletion', (tx) async {
      if ((await tx.get(ref)).exists) tx.update(ref, {'deleting': true});
    });
    final expenses = await wallet
        .collection('expenses')
        .where('listId', isEqualTo: list.id)
        .get();
    for (final doc in expenses.docs) {
      await deleteWalletExpense(
          list: list, expense: ExpenseRecordMapper.fromDoc(doc));
    }
    await _deleteListReceipts(ReceiptScope.wallet(listId: list.id));
    await _runFinancialTransaction('finishWalletListDeletion', (tx) async {
      final current = await tx.get(ref);
      if (!current.exists) return;
      if (numberFrom(current.data()?['total']).abs() > 0.000001) {
        throw StateError('لم يكتمل حذف العناصر؛ أعد المحاولة');
      }
      tx.delete(ref);
    });
  }
}
