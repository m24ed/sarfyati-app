import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/theme/app_theme.dart';
import 'onboarding_illustration.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _pageController = PageController();
  final _page = 0.obs;

  static const _items = [
    (
      OnboardingScene.accounts,
      'حسابات مرتبة، قرارات أوضح',
      'أنشئ حسابًا لكل فترة أو مشروع، ثم رتّب مصاريفه في قوائم وقوائم فرعية.',
    ),
    (
      OnboardingScene.privacy,
      'خصوصية كاملة لكل عميل',
      'كل عميل يرى قوائمه ومصروفاته وسلفه فقط، بينما تبقى الصورة الكاملة عند مالك الحساب.',
    ),
    (
      OnboardingScene.wallet,
      'الصندوق والمحفظة في مكان واحد',
      'تابع الصناديق المتعددة، انقل الأموال، وسجّل المصروفات الخاصة وعمليات التسديد بسهولة.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: Get.find<SessionController>().completeOnboarding,
                  child: const Text('تخطي'),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _items.length,
                  onPageChanged: (value) => _page.value = value,
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 30),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 330),
                            child: AspectRatio(
                              aspectRatio: 320 / 220,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(36),
                                  border: Border.all(
                                    color: AppColors.primary
                                        .withValues(alpha: .12),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primary
                                          .withValues(alpha: .08),
                                      blurRadius: 28,
                                      offset: const Offset(0, 14),
                                    ),
                                  ],
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: OnboardingIllustration(scene: item.$1),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 38),
                          Text(
                            item.$2,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            item.$3,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyLarge
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.outline,
                                  height: 1.65,
                                ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 28),
                child: Obx(() => Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            _items.length,
                            (index) => AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: _page.value == index ? 28 : 8,
                              height: 8,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                color: _page.value == index
                                    ? AppColors.primary
                                    : Theme.of(context).dividerColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: () {
                            if (_page.value == _items.length - 1) {
                              Get.find<SessionController>()
                                  .completeOnboarding();
                            } else {
                              _pageController.nextPage(
                                duration: const Duration(milliseconds: 350),
                                curve: Curves.easeOutCubic,
                              );
                            }
                          },
                          child: SizedBox(
                            width: double.infinity,
                            child: Text(
                              _page.value == _items.length - 1
                                  ? 'ابدأ الآن'
                                  : 'التالي',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    )),
              ),
            ],
          ),
        ),
      );
}
