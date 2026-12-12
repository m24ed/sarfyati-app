import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/core/widgets/list_card_content.dart';
import 'package:sarfiyat_app/core/widgets/ui_kit.dart';

void main() {
  for (final width in [320.0, 390.0]) {
    testWidgets(
        'list titles stay beside the icon and amounts follow dates at $width',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const title = 'صرفيات تعديل البيت والمشتريات الإضافية للمنزل';
      var action = false;
      await tester.pumpWidget(MaterialApp(
          home: Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                  data:
                      const MediaQueryData(textScaler: TextScaler.linear(1.4)),
                  child: Scaffold(
                      body: Padding(
                          padding: const EdgeInsets.all(20),
                          child: SoftCard(
                              radius: 32,
                              child: ListCardContent(
                                  title: title,
                                  date: 'الأربعاء، 26 أغسطس 2026',
                                  unitDetails: '1 × د.ع 139,000',
                                  leading: const IconBadge(Icons.receipt),
                                  amount: const Text('د.ع 1,508,000'),
                                  actions: [
                                    IconButton(
                                        onPressed: () => action = true,
                                        icon: const Icon(Icons.more_horiz))
                                  ]))))))));
      final text = tester.widget<Text>(find.text(title));
      expect(text.maxLines, 2);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(
          tester.getRect(find.text('د.ع 1,508,000')).top,
          greaterThan(
              tester.getRect(find.text('الأربعاء، 26 أغسطس 2026')).bottom));
      final dateRect = tester.getRect(find.text('الأربعاء، 26 أغسطس 2026'));
      final unitRect = tester.getRect(find.text('1 × د.ع 139,000'));
      expect(dateRect.top, unitRect.top);
      expect(dateRect.right, lessThan(unitRect.left));
      final titleRect = tester.getRect(find.text(title));
      final iconRect = tester.getRect(find.byType(IconBadge));
      expect(titleRect.top, greaterThanOrEqualTo(iconRect.top - 0.1));
      expect(titleRect.bottom, lessThanOrEqualTo(iconRect.bottom + 0.1));
      await tester.tap(find.byType(IconButton));
      expect(action, true);
      expect(tester.takeException(), isNull);
    });
  }
}
