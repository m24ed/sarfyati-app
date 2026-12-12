import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/services/task_reminders.dart';
import 'package:sarfiyat_app/data/app_repository.dart';

class UserStub extends Fake implements User {
  UserStub(this.uid);
  @override
  final String uid;
}

// Intentional test double for the Firestore platform boundary; never used in production.
// ignore: subtype_of_sealed_class
class CollectionStub extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  final events =
      StreamController<QuerySnapshot<Map<String, dynamic>>>.broadcast();
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) => RefStub(this);
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots(
          {bool includeMetadataChanges = false,
          ListenSource source = ListenSource.defaultSource}) =>
      events.stream;
}

// Intentional test double for the Firestore platform boundary; never used in production.
// ignore: subtype_of_sealed_class
class RefStub extends Fake implements DocumentReference<Map<String, dynamic>> {
  RefStub(this.items);
  final CollectionStub items;
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) => items;
}

class SnapshotStub extends Fake implements QuerySnapshot<Map<String, dynamic>> {
  SnapshotStub(this.docs);
  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
}

// Intentional test double for the Firestore platform boundary; never used in production.
// ignore: subtype_of_sealed_class
class DocStub extends Fake
    implements QueryDocumentSnapshot<Map<String, dynamic>> {
  DocStub(this.id, this.fields);
  @override
  final String id;
  final Map<String, dynamic> fields;
  @override
  Map<String, dynamic> data() => fields;
}

class RepoStub extends Fake implements AppRepository {
  final auth = StreamController<User?>.broadcast();
  final items = CollectionStub();
  @override
  User? currentUser;
  @override
  Stream<User?> get authChanges => auth.stream;
  @override
  CollectionReference<Map<String, dynamic>> get users => items;
  void login(String? uid) {
    currentUser = uid == null ? null : UserStub(uid);
    auth.add(currentUser);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('reminders sync only open tasks and clear owner on logout', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TaskReminders.channel, (call) async {
      calls.add(call);
      return call.method == 'permission' ? true : null;
    });
    final repo = RepoStub(), service = TaskReminders();
    service.start(repo);
    Future<void> flush() async {
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    repo.login('alice');
    await flush();
    expect(calls.last.method, 'owner');
    expect(calls.last.arguments, 'alice');
    final data = <String, dynamic>{
      'kind': 'task',
      'title': 'فاتورة',
      'done': false,
      'reminderAt':
          Timestamp.fromDate(DateTime.now().add(const Duration(hours: 1)))
    };
    repo.items.events.add(SnapshotStub([
      DocStub('a', data),
      DocStub('b', {...data, 'done': true}),
      DocStub('c', {...data, 'reminderAt': null})
    ]));
    await flush();
    final args = calls.last.arguments as Map;
    expect(args['owner'], 'alice');
    expect((args['tasks'] as List).length, 1);
    expect((args['tasks'] as List).single['key'], 'alice/a');
    repo.items.events.add(SnapshotStub([
      DocStub('a', {...data, 'done': true})
    ]));
    await flush();
    expect((calls.last.arguments as Map)['tasks'], isEmpty);
    repo.login(null);
    await flush();
    expect(calls.last.method, 'owner');
    expect(calls.last.arguments, '');
    final count = calls.length;
    repo.items.events.add(SnapshotStub([DocStub('stale', data)]));
    await flush();
    expect(calls.length, count);
    expect(await TaskReminders.requestPermission(), isTrue);
    await service.dispose();
    await repo.auth.close();
    await repo.items.events.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TaskReminders.channel, null);
  });
}
