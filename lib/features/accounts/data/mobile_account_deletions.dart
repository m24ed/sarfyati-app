import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:rxdart/rxdart.dart';
import '../../../core/models/domain_models.dart';

typedef _AccountKey = ({String uid, String id});

/// The server owns cleanup. Suppress accepted jobs even if a cached directory
/// or an intermediate Firestore snapshot still includes the account.
class MobileAccountDeletions {
  final _accepted = BehaviorSubject<Set<_AccountKey>>.seeded({});
  final _requests = <_AccountKey, Future<bool>>{};
  final sending = ValueNotifier<Set<_AccountKey>>({});

  bool get enabled =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Stream<List<FinancialAccount>> visible(
          String uid, Stream<List<FinancialAccount>> source) =>
      !enabled
          ? source
          : Rx.combineLatest2(
              source,
              _accepted,
              (accounts, hidden) => accounts
                  .where(
                      (account) => !hidden.contains((uid: uid, id: account.id)))
                  .toList());

  Future<bool> request(
      String uid, String id, Future<String> Function() submit) {
    final key = (uid: uid, id: id);
    return _requests.putIfAbsent(key, () async {
      sending.value = {...sending.value, key};
      try {
        final status = await submit();
        if (!const {'pending', 'running', 'retry', 'verifying', 'complete'}
            .contains(status)) {
          throw const FormatException('تعذّر تأكيد قبول طلب الحذف');
        }
        if (!_accepted.isClosed) _accepted.add({..._accepted.value, key});
        return status == 'complete';
      } finally {
        _requests.remove(key);
        if (!_accepted.isClosed) {
          sending.value = {...sending.value}..remove(key);
        }
      }
    });
  }

  void dispose() {
    unawaited(_accepted.close());
    sending.dispose();
  }
}
