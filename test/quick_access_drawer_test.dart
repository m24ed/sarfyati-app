import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/features/home/quick_access_drawer.dart';

Widget harness({bool reducedMotion = false}) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
      home: QuickAccessDrawer(
        menu: (context, close) => Material(
            child: SafeArea(
                child: ListView(children: [
          TextButton(onPressed: close, child: const Text('Close drawer')),
          for (var i = 0; i < 30; i++) ListTile(title: Text('Shortcut $i')),
        ]))),
        child: Builder(
            builder: (context) => Scaffold(
                    body: ListView(children: [
                  TextButton(
                      key: const ValueKey('avatar'),
                      onPressed: () => QuickAccessDrawer.open(context),
                      child: const Text('Avatar')),
                  const TextField(key: ValueKey('input')),
                  for (var i = 0; i < 40; i++) ListTile(title: Text('Row $i')),
                ]))),
      ),
    );

void main() {
  Future<void> mount(WidgetTester tester, {bool reducedMotion = false}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(harness(reducedMotion: reducedMotion));
  }

  testWidgets('avatar opens, outside tap closes and preserves page input',
      (tester) async {
    await mount(tester);
    await tester.enterText(find.byKey(const ValueKey('input')), 'saved value');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.tap(find.byKey(const ValueKey('avatar')));
    await tester.pumpAndSettle();
    expect(find.text('Close drawer').hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('avatar')).hitTestable(), findsNothing);
    await tester.tapAt(const Offset(35, 400));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('avatar')).hitTestable(), findsOneWidget);
    expect(find.text('saved value'), findsOneWidget);
  });

  testWidgets('right to left drag follows finger and reverse drag closes',
      (tester) async {
    await mount(tester);
    final gesture = await tester.startGesture(const Offset(370, 360));
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-120, 0));
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(const ValueKey('avatar'))).dx,
        lessThan(-50));
    await gesture.moveBy(const Offset(-150, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Close drawer').hitTestable(), findsOneWidget);
    await tester.dragFrom(const Offset(25, 400), const Offset(310, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('avatar')).hitTestable(), findsOneWidget);
  });

  testWidgets('vertical scrolling does not open drawer', (tester) async {
    await mount(tester);
    await tester.dragFrom(const Offset(220, 650), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Close drawer').hitTestable(), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back and Escape dismiss without removing home route',
      (tester) async {
    await mount(tester);
    await tester.tap(find.byKey(const ValueKey('avatar')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('avatar')).hitTestable(), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('avatar')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('avatar')).hitTestable(), findsOneWidget);
  });

  testWidgets('reduced motion opens and closes immediately', (tester) async {
    await mount(tester, reducedMotion: true);
    await tester.tap(find.byKey(const ValueKey('avatar')));
    await tester.pump();
    expect(find.text('Close drawer').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Close drawer'));
    await tester.pump();
    expect(find.byKey(const ValueKey('avatar')).hitTestable(), findsOneWidget);
  });
}
