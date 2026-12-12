import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/features/home/quick_access_drawer.dart';

void main() {
  testWidgets('transparent home pages never reveal menu through their canvas',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final captureKey = GlobalKey();
    final drawerKey = GlobalKey<QuickAccessDrawerState>();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      builder: (context, child) => AppCanvas(child: child!),
      home: RepaintBoundary(
          key: captureKey,
          child: QuickAccessDrawer(
            key: drawerKey,
            menu: (context, close) => const ColoredBox(
                color: Color(0xFFFF00FF),
                child: Center(child: Text('Menu content'))),
            child: const Scaffold(body: SizedBox.expand()),
          )),
    ));

    Future<List<int>> pixel(int x, int y) async {
      final result = await tester.runAsync(() async {
        final boundary = captureKey.currentContext!.findRenderObject()
            as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes =
            await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final offset = (y * image.width + x) * 4;
        final value = bytes!.buffer.asUint8List().sublist(offset, offset + 4);
        image.dispose();
        return value;
      });
      return result!;
    }

    expect(find.text('Menu content'), findsNothing);
    final closedPixel = await pixel(200, 420);
    expect(closedPixel[0], lessThan(50));
    expect(closedPixel[3], 255);

    // At this point the preview overlaps the menu horizontally. Its transparent
    // Scaffold must still show only its own app canvas, not the menu underneath.
    final gesture = await tester.startGesture(const Offset(370, 200));
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-80, 0));
    await tester.pump();
    expect(find.text('Menu content'), findsOneWidget);
    final movingPixel = await pixel(200, 420);
    expect(movingPixel[0], lessThan(50));
    expect(movingPixel[3], 255);
    await gesture.moveBy(const Offset(-220, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(await pixel(300, 600), [255, 0, 255, 255]);

    drawerKey.currentState!.close();
    await tester.pumpAndSettle();
    expect(find.text('Menu content'), findsNothing);
    expect(await pixel(200, 420), closedPixel);
  });
}
