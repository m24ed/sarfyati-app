import 'dart:async';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/app_repository.dart';
import '../../core/models/personal_planner.dart';
import '../../core/models/financial_commitment_models.dart';

enum NoticeKind { task, debt, installment }

class AppNotice {
  const AppNotice(
      {required this.id,
      required this.title,
      required this.body,
      required this.date,
      required this.kind});
  final String id, title, body;
  final DateTime date;
  final NoticeKind kind;
}

List<AppNotice> buildNotices(
    {required DateTime now,
    List<PlannerItem> tasks = const [],
    List<DebtRecord> debts = const [],
    List<InstallmentPlanRecord> installments = const []}) {
  final horizon = DateTime(now.year, now.month, now.day + 4);
  bool due(DateTime? date) => date != null && date.isBefore(horizon);
  String id(String prefix, String key, DateTime date) =>
      '$prefix:$key:${date.millisecondsSinceEpoch}';
  return <AppNotice>[
    for (final t in tasks)
      if (t.kind == PlannerKind.task && !t.done && due(t.date('reminderAt')))
        AppNotice(
            id: id('task', t.id, t.date('reminderAt')!),
            title: t.title,
            body: 'لديك مهمة بموعد تذكير. اضغط لمراجعة مهامك.',
            date: t.date('reminderAt')!,
            kind: NoticeKind.task),
    for (final d in debts)
      if (!d.isCompleted && due(d.nextDueDate))
        AppNotice(
            id: id('debt', d.id, d.nextDueDate!),
            title: d.isAdvance
                ? 'موعد سلفة • ${d.partyName}'
                : 'موعد دين • ${d.partyName}',
            body: d.direction == DebtDirection.iOwe
                ? 'راجع الدفعة المستحقة عليك.'
                : 'راجع الدفعة المستحقة لك.',
            date: d.nextDueDate!,
            kind: NoticeKind.debt),
    for (final p in installments)
      if (!p.isCompleted && due(p.nextDueDate))
        AppNotice(
            id: id('installment', p.id, p.nextDueDate!),
            title: 'موعد قسط • ${p.itemName}',
            body: 'راجع خطة الأقساط والدفعات المسجلة.',
            date: p.nextDueDate!,
            kind: NoticeKind.installment),
  ]..sort((a, b) => a.date.compareTo(b.date));
}

class NotificationsController extends GetxController {
  NotificationsController(this.repository, this.preferences);
  final AppRepository repository;
  final SharedPreferences preferences;
  final items = <AppNotice>[].obs;
  final readIds = <String>{}.obs;
  final loading = true.obs;
  final failed = false.obs;
  StreamSubscription? _auth;
  final List<StreamSubscription> _subscriptions = [];
  Timer? _clock;
  String? _owner;
  int _generation = 0;
  List<PlannerItem> _tasks = [];
  List<DebtRecord> _debts = [];
  List<InstallmentPlanRecord> _installments = [];
  final Set<String> _ready = {};
  int get unreadCount => items.where((n) => !readIds.contains(n.id)).length;
  @override
  void onInit() {
    super.onInit();
    _auth = repository.authChanges.listen((user) => _bind(user?.uid));
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => _refresh());
  }

  void retry() => _bind(repository.currentUser?.uid);
  void _bind(String? owner) {
    final generation = ++_generation;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    _owner = owner;
    _tasks = [];
    _debts = [];
    _installments = [];
    _ready.clear();
    items.clear();
    readIds.clear();
    failed.value = false;
    loading.value = owner != null;
    if (owner == null) return;
    readIds
        .addAll(preferences.getStringList('notifications.read:$owner') ?? []);
    void changed(String source) {
      if (generation != _generation) return;
      _ready.add(source);
      loading.value = _ready.length < 3 && !failed.value;
      _refresh();
    }

    void error(Object error) {
      if (generation == _generation) {
        failed.value = true;
        loading.value = false;
      }
    }

    _subscriptions.add(repository.watchPlanner(owner).listen((v) {
      if (generation != _generation) return;
      _tasks = v;
      changed('tasks');
    }, onError: error));
    _subscriptions.add(repository.watchDebts().listen((v) {
      if (generation != _generation) return;
      _debts = v;
      changed('debts');
    }, onError: error));
    _subscriptions.add(repository.watchInstallmentPlans().listen((v) {
      if (generation != _generation) return;
      _installments = v;
      changed('installments');
    }, onError: error));
  }

  void _refresh() {
    if (_owner == null) return;
    items.assignAll(buildNotices(
        now: DateTime.now(),
        tasks: _tasks,
        debts: _debts,
        installments: _installments));
  }

  Future<void> markRead(Iterable<String> ids) async {
    final owner = _owner;
    if (owner == null) return;
    readIds.addAll(ids);
    await preferences.setStringList(
        'notifications.read:$owner', readIds.toList());
  }

  @override
  void onClose() {
    _generation++;
    _auth?.cancel();
    _clock?.cancel();
    for (final s in _subscriptions) {
      s.cancel();
    }
    super.onClose();
  }
}
