import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/personal_planner.dart';

Map<String, dynamic> planner({String kind = 'goal'}) => {
      'kind': kind,
      'title': 'هدف تجريبي',
      'detail': '',
      'category': 'إلكترونيات',
      'subcategory': 'هاتف',
      'goalType': 'purchase',
      'target': kind == 'goal' ? 1000.0 : 0.0,
      'progress': 0.0,
      'done': false,
      'days': <String>[],
      'entries': <Map<String, dynamic>>[],
      'startsAt': Timestamp.fromDate(DateTime(2026, 9, 1)),
      'endsAt': Timestamp.fromDate(DateTime(2026, 9, 7))
    };
void main() {
  test('saving adds, reverses, completes, and rejects exceeding target', () {
    final data = planner();
    final first = goalProgressUpdate(PlannerItem('g', data),
        operationId: 'a', amount: 400, date: DateTime(2026, 9, 1));
    final item = PlannerItem('g', {...data, ...first});
    expect(item.progress, 400);
    expect(item.fraction, .4);
    expect(item.completed, isFalse);
    expect(
        goalProgressUpdate(item,
            operationId: 'a', amount: 400, date: DateTime(2026, 9, 1)),
        isEmpty);
    expect(
        () => goalProgressUpdate(item,
            operationId: 'x', amount: 601, date: DateTime(2026)),
        throwsFormatException);
    expect(
        () => goalProgressUpdate(item,
            operationId: 'x', amount: -401, date: DateTime(2026)),
        throwsFormatException);
    final correction = goalProgressUpdate(item,
        operationId: 'b', amount: -100, date: DateTime(2026, 9, 2));
    expect(correction['progress'], 300);
    final finalData = goalProgressUpdate(item,
        operationId: 'c', amount: 600, date: DateTime(2026, 9, 3));
    expect(PlannerItem('g', {...item.data, ...finalData}).completed, isTrue);
    expect(data['entries'], isEmpty);
  });
  test('challenge checks inclusive dates, no future entries, toggles once', () {
    final data = planner(kind: 'challenge');
    final item = PlannerItem('c', data);
    expect(item.duration, 7);
    final days =
        challengeDaysUpdate(item, DateTime(2026, 9, 2), DateTime(2026, 9, 3));
    expect(days, ['2026-09-02']);
    final updated = PlannerItem('c', {...data, 'days': days});
    expect(updated.fraction, 1 / 7);
    expect(
        challengeDaysUpdate(updated, DateTime(2026, 9, 2), DateTime(2026, 9, 3),
            checked: true),
        ['2026-09-02']);
    expect(
        challengeDaysUpdate(
            updated, DateTime(2026, 9, 2), DateTime(2026, 9, 3)),
        isEmpty);
    expect(
        () => challengeDaysUpdate(
            item, DateTime(2026, 9, 4), DateTime(2026, 9, 3)),
        throwsFormatException);
    expect(
        () => challengeDaysUpdate(
            item, DateTime(2026, 8, 31), DateTime(2026, 9, 3)),
        throwsFormatException);
    expect(
        () => challengeDaysUpdate(
            item, DateTime(2026, 9, 8), DateTime(2026, 9, 9)),
        throwsFormatException);
    expect(calendarDays(DateTime(2024, 2, 28), DateTime(2024, 3, 1)), 3);
  });
  test('validation rejects invalid taxonomy, title, date range and target', () {
    validatePlanner(planner());
    for (final data in [
      {...planner(), 'title': ''},
      {...planner(), 'subcategory': 'غير موجود'},
      {...planner(), 'progress': 1001},
      {...planner(), 'target': double.infinity},
      {
        ...planner(kind: 'challenge'),
        'endsAt': Timestamp.fromDate(DateTime(2026, 8, 1))
      }
    ]) {
      expect(() => validatePlanner(data), throwsFormatException);
    }
  });
  test('nonmonetary goal and tasks complete explicitly', () {
    expect(
        PlannerItem('g', {...planner(), 'target': 0, 'done': true}).completed,
        isTrue);
    expect(
        PlannerItem('t', {...planner(kind: 'task'), 'done': false}).completed,
        isFalse);
    expect(PlannerItem('t', {...planner(kind: 'task'), 'done': true}).completed,
        isTrue);
  });
}
