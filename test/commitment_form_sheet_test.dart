import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/features/commitments/financial_commitments_pages.dart';

void main() {
  testWidgets('commitment form does not apply keyboard inset twice',
      (tester) async {
    final key = GlobalKey<FormState>();
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(400, 700),
          viewInsets: EdgeInsets.only(bottom: 320),
        ),
        child: Scaffold(
          body: FormSheet(
            title: 'عملية جديدة',
            formKey: key,
            children: const [TextField(), TextField(), TextField()],
          ),
        ),
      ),
    ));
    final padding = tester.widget<Padding>(
      find.byKey(const ValueKey('commitment-form-padding')),
    );
    expect(padding.padding, const EdgeInsets.fromLTRB(20, 10, 20, 24));
    expect(
        find.byKey(const ValueKey('commitment-form-scroll')), findsOneWidget);
  });
}
