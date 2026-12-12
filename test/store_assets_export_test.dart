import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Explicit export only; does not add artifacts to ordinary test runs.
void main() {
  testWidgets('export store icon and feature graphic', (tester) async {
    if (!const bool.fromEnvironment('EXPORT_STORE_ASSETS')) return;
    await (FontLoader('IBMPlexSansArabic')
          ..addFont(
              rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf')))
        .load();
    final key = GlobalKey();
    Future<void> save(String name, Size size, Widget content) async {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'IBMPlexSansArabic'),
        home: RepaintBoundary(
            key: key,
            child: Directionality(
                textDirection: TextDirection.rtl,
                child: Material(color: Colors.white, child: content))),
      ));
      await tester.pumpAndSettle();
      await tester.runAsync(() => precacheImage(
          const AssetImage('assets/images/app_icon.png'), key.currentContext!));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory('output/store').create(recursive: true);
        await File('output/store/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(tester.takeException(), isNull);
    }

    await save('app-icon-512', const Size(512, 512),
        ColoredBox(color: Colors.black,
          child: Image.asset('assets/images/app_icon.png', fit: BoxFit.cover)));
    await save(
        'feature-graphic-1024x500',
        const Size(1024, 500),
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 56),
            child: Row(children: [
              const Expanded(
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('صرفيات',
                        style: TextStyle(
                            fontSize: 76,
                            fontWeight: FontWeight.w700,
                            color: Color(0xff071c72))),
                    SizedBox(height: 18),
                    Text('مصروفاتك والتزاماتك\nفي مكان واحد',
                        style: TextStyle(
                            fontSize: 30,
                            height: 1.7,
                            color: Color(0xff26395c))),
                  ])),
              const SizedBox(width: 24),
              Image.asset('assets/images/app_icon.png',
                  width: 390, height: 390),
            ])));
    await tester.binding.setSurfaceSize(null);
  });
}
