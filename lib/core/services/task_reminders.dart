import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../data/app_repository.dart';
import '../models/personal_planner.dart';

class TaskReminders {
  static const channel = MethodChannel('sarfiyat/task_reminders');
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static Future<bool> requestPermission() async {
    if (!supported) return false;
    try {
      return await channel.invokeMethod<bool>('permission') ?? false;
    } catch (_) {
      return false;
    }
  }

  StreamSubscription? _auth, _items;
  int _generation = 0;
  Future<void> _queue = Future.value();
  void start(AppRepository repo) {
    if (!supported) return;
    _auth = repo.authChanges.listen((user) {
      final generation = ++_generation;
      _queue = _queue.then((_) async {
        await _items?.cancel();
        if (generation != _generation) return;
        await channel.invokeMethod('owner', user?.uid ?? '');
        if (user == null) return;
        final owner = user.uid;
        _items = repo.watchPlanner(owner).listen((items) {
          final tasks = items
              .where((i) =>
                  i.kind == PlannerKind.task &&
                  !i.done &&
                  i.date('reminderAt') != null)
              .map((i) => {
                    'key': '$owner/${i.id}',
                    'title': i.title,
                    'at': i.date('reminderAt')!.millisecondsSinceEpoch,
                  })
              .toList();
          _queue = _queue.then((_) async {
            if (generation == _generation && repo.currentUser?.uid == owner) {
              await channel
                  .invokeMethod('sync', {'owner': owner, 'tasks': tasks});
            }
          }).catchError((Object e) {
            if (kDebugMode) debugPrint('Task reminder scheduling failed');
          });
        }, onError: (Object e) {
          if (kDebugMode) debugPrint('Task reminders waiting for data');
        });
      }).catchError((Object e) {
        if (kDebugMode) debugPrint('Task reminders unavailable');
      });
    });
  }

  Future<void> dispose() async {
    await _auth?.cancel();
    await _items?.cancel();
  }
}
