import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/features/treasury/treasury_action_dock.dart';

void main() {
  testWidgets('bottom actions stay fixed while history scrolls and both work',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var adds = 0;
    var transfers = 0;
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
            body: Column(children: [
          Expanded(
              child: ListView(
                  children: List.generate(
                      30, (i) => ListTile(title: Text('Transaction $i'))))),
          TreasuryActionDock(
              onAdd: () => adds++, onTransfer: () => transfers++),
        ]))));
    final before = tester.getRect(find.byType(TreasuryActionDock));
    await tester.drag(find.byType(ListView), const Offset(0, -250));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(TreasuryActionDock)), before);
    expect(find.text('إضافة سلفة'), findsNothing);
    expect(find.text('ترحيل'), findsNothing);
    await tester.tap(find.text('عملية جديدة'));
    await tester.pumpAndSettle();
    expect(adds, 0);
    expect(transfers, 0);
    await tester.tap(find.text('إضافة سلفة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عملية جديدة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ترحيل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عملية جديدة'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(adds, 1);
    expect(transfers, 1);
    expect(tester.takeException(), isNull);
  });
}
