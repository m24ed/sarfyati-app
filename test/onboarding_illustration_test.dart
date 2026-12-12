import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarfiyat_app/features/onboarding/onboarding_illustration.dart';

void main() {
  testWidgets('onboarding uses three composed illustrations', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1024, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            key: ValueKey('illustrations-preview'),
            children: [
              SizedBox(
                width: 320,
                height: 220,
                child: OnboardingIllustration(scene: OnboardingScene.accounts),
              ),
              SizedBox(
                width: 320,
                height: 220,
                child: OnboardingIllustration(scene: OnboardingScene.privacy),
              ),
              SizedBox(
                width: 320,
                height: 220,
                child: OnboardingIllustration(scene: OnboardingScene.wallet),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(const ValueKey('illustrations-preview')),
      matchesGoldenFile('goldens/onboarding_illustrations.png'),
    );
    expect(find.byType(OnboardingIllustration), findsNWidgets(3));
    expect(find.byType(CustomPaint), findsAtLeastNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}
