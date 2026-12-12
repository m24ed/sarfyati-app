import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/models/domain_models.dart';
import '../../data/app_repository.dart';

/// Own the subscription so changing selection does not restart account loading.
class AccountsStreamView extends StatefulWidget {
  const AccountsStreamView(
      {super.key,
      required this.repository,
      required this.profile,
      required this.builder,
      this.archived = false,
      this.onRetry});
  final AppRepository repository;
  final AppUserProfile profile;
  final bool archived;
  final Future<void> Function()? onRetry;
  final Widget Function(BuildContext, List<FinancialAccount>) builder;

  @override
  State<AccountsStreamView> createState() => _AccountsStreamViewState();
}

class _AccountsStreamViewState extends State<AccountsStreamView> {
  late Stream<List<FinancialAccount>> _stream;
  Timer? _timer;
  bool _timedOut = false;
  int _generation = 0;
  String get _scope => '${widget.profile.uid}:${widget.profile.name}:'
      '${widget.profile.accountIds.join(',')}:${widget.archived}';
  late String _subscribedScope;

  void _subscribe() {
    _timer?.cancel();
    _timedOut = false;
    _subscribedScope = _scope;
    _generation++;
    _stream = widget.repository
        .watchAccounts(widget.profile, archived: widget.archived);
    _timer = Timer(const Duration(seconds: 12), () {
      if (mounted) setState(() => _timedOut = true);
    });
  }

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant AccountsStreamView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_scope != _subscribedScope ||
        oldWidget.profile != widget.profile ||
        oldWidget.repository != widget.repository) {
      _subscribe();
    }
  }

  Future<void> _retry() async {
    setState(_subscribe);
    try {
      await widget.onRetry?.call();
    } catch (_) {
      // The restarted stream reports read failures and remains able to recover.
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<FinancialAccount>>(
        key: ValueKey('$_subscribedScope:$_generation'),
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            _timer?.cancel();
            return widget.builder(context, snapshot.data!);
          }
          if (snapshot.hasError ||
              _timedOut ||
              snapshot.connectionState == ConnectionState.done) {
            _timer?.cancel();
            final permission = snapshot.error is FirebaseException &&
                (snapshot.error as FirebaseException).code ==
                    'permission-denied';
            return Center(
                child: SingleChildScrollView(
                    child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.cloud_off_outlined, size: 40),
                const SizedBox(height: 16),
                const Text('تعذر تحميل الحسابات',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                    permission
                        ? 'تعذر الوصول إلى الحسابات المرتبطة. أعد المحاولة لتحديث الدعوات والصلاحيات.'
                        : 'لم يكتمل الاتصال. أعد المحاولة؛ ستظهر الحسابات عند وصول البيانات.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة المحاولة')),
              ]),
            )));
          }
          return const Center(child: CircularProgressIndicator());
        },
      );
}
