import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/models/personal_note.dart';

void main() {
  test('personal notes search title and body and keep pinned first', () {
    final notes = [
      PersonalNote(
          id: 'a',
          title: 'فاتورة',
          body: 'كهرباء',
          pinned: false,
          updatedAt: DateTime(2026, 9, 17)),
      PersonalNote(
          id: 'b',
          title: 'موعد',
          body: 'مراجعة فاتورة الماء',
          pinned: true,
          updatedAt: DateTime(2026, 9, 1)),
      PersonalNote(
          id: 'c',
          title: 'شراء',
          body: 'حاسبة',
          pinned: false,
          updatedAt: DateTime(2026, 9, 15)),
    ];
    expect(filterPersonalNotes(notes, '').map((n) => n.id), ['b', 'a', 'c']);
    expect(filterPersonalNotes(notes, ' فاتورة ').map((n) => n.id), ['b', 'a']);
    expect(filterPersonalNotes(notes, 'كهرباء').single.id, 'a');
    expect(filterPersonalNotes(notes, 'مفقود'), isEmpty);
    expect(notes.first.id, 'a');
  });
}
