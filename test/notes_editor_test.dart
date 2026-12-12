import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/features/notes/notes_page.dart';

class _UnusedRepository implements AppRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
      'notes editor validates title and scrolls with a small keyboard viewport',
      (tester) async {
    await (FontLoader('IBMPlexSansArabic')
          ..addFont(
              rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf')))
        .load();
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
              key: const ValueKey('notes-preview'),
              child: Scaffold(
                  body: SafeArea(
                      child: NoteEditor(
                          repository: _UnusedRepository(),
                          ownerUid: 'preview',
                          id: 'draft'))))),
    ));
    await tester.tap(find.text('حفظ الملاحظة'));
    await tester.pumpAndSettle();
    expect(find.text('أضف عنوانًا للملاحظة'), findsOneWidget);
    await tester.enterText(
        find.byType(TextField).first, 'أفكار لمشتريات البيت');
    await tester.enterText(find.byType(TextField).last,
        'أتأكد من قياسات الرفوف قبل الشراء، وأقارن الألوان مع أثاث الغرفة.');
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('notes-preview')));
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('tmp/notes-editor-preview.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    tester.view.physicalSize = const Size(320, 350);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('حفظ الملاحظة'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
