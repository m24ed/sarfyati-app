import 'package:flutter/foundation.dart';
import 'app_tour.dart';
import '../../data/app_repository.dart';
import '../savings/shared_savings_page.dart';
import '../planner/planner_page.dart';
import '../notes/notes_hub.dart';
import '../../core/models/personal_planner.dart';
import 'package:solar_icons/solar_icons.dart';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';

import '../accounts/accounts_page.dart';
import '../clients/clients_page.dart';
import '../commitments/commitments_page.dart';
import '../dashboard/dashboard_page.dart';
import '../profile/profile_page.dart';
import '../reports/reports_page.dart';
import 'quick_add_flow.dart';
import '../wallet/wallet_page.dart';
import '../wallet/wallet_planning_tab.dart';
import '../dashboard/home_finance_tools.dart';
import 'quick_access_drawer.dart';
import 'quick_access_menu.dart';

part 'mobile_navigation.dart';

class HomeNavigationController extends GetxController {
  final index = 0.obs;
  void open(int value) => index.value = value.clamp(0, 3);
  void openReports() => Get.to(() => const ReportsPage());
  void openCommitments() => Get.to(() => const CommitmentsPage());
  void openClients() => Get.to(() => const ClientsPage());
  void openFinanceTool(HomeFinanceTool tool) {
    switch (tool) {
      case HomeFinanceTool.budget:
        Get.to(
            () => const FinancialPlanningPage(section: PlanningSection.budget));
      case HomeFinanceTool.recurring:
        Get.to(() =>
            const FinancialPlanningPage(section: PlanningSection.recurring));
      case HomeFinanceTool.debt:
        Get.to(() =>
            const CommitmentsPage(operationType: CommitmentOperationType.debt));
      case HomeFinanceTool.installment:
        Get.to(() => const CommitmentsPage(
            operationType: CommitmentOperationType.installment));
      case HomeFinanceTool.advance:
        Get.to(() => const CommitmentsPage(
            operationType: CommitmentOperationType.advance));
      case HomeFinanceTool.goals:
        Get.to(() => const PlannerPage(kind: PlannerKind.goal));
      case HomeFinanceTool.challenges:
        Get.to(() => const PlannerPage(kind: PlannerKind.challenge));
      case HomeFinanceTool.savings:
        Get.to(() => const SharedSavingsPage());
      case HomeFinanceTool.notes:
        Get.to(() => const NotesHub());
      case HomeFinanceTool.reports:
        openReports();
    }
  }
}

class HomeShell extends StatelessWidget {
  HomeShell({super.key});

  final navigation = Get.put(HomeNavigationController());

  static const _pages = [
    DashboardPage(),
    AccountsPage(),
    HomeWalletPage(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) => AppTourHost(
      userId: Get.find<AppRepository>().currentUser?.uid,
      showHome: () => navigation.open(0),
      onPageChanged: navigation.open,
      child: PopScope(
        canPop: false,
        child: Obx(
          () => AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: QuickAccessDrawer(
              menu: (context, close) =>
                  QuickAccessMenu(navigation: navigation, close: close),
              child: HomeNavigationScaffold(
                body: ResponsiveHomeLayout(
                  selectedIndex: navigation.index.value,
                  onSelected: (value) {
                    HapticFeedback.selectionClick();
                    navigation.open(value);
                  },
                  onAdd: () => showHomeQuickAdd(context),
                  child: IndexedStack(
                      index: navigation.index.value, children: _pages),
                ),
                bottomNavigationBar: MediaQuery.sizeOf(context).width >= 900
                    ? null
                    : GlassNavigationDock(
                        selectedIndex: navigation.index.value,
                        onSelected: (value) {
                          HapticFeedback.selectionClick();
                          navigation.open(value);
                        },
                        onAdd: () => showHomeQuickAdd(context),
                      ),
              ),
            ),
          ),
        ),
      ));
}

/// Keeps page state mounted while switching between phone and desktop navigation.
class ResponsiveHomeLayout extends StatelessWidget {
  const ResponsiveHomeLayout(
      {super.key,
      required this.child,
      required this.selectedIndex,
      required this.onSelected,
      required this.onAdd});
  final Widget child;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              SafeArea(
                child: NavigationRail(
                  extended: constraints.maxWidth >= 1200,
                  scrollable: true,
                  minExtendedWidth: 200,
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onSelected,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: IconButton.filled(
                      key: const ValueKey('tour-add'),
                      tooltip: 'إضافة سريعة',
                      onPressed: onAdd,
                      icon: const Icon(SolarIconsOutline.addCircle),
                    ),
                  ),
                  destinations: GlassNavigationDock._items
                      .map((item) => NavigationRailDestination(
                            icon: Icon(item.icon,
                                key: ValueKey(
                                    'navigation-tab-${GlassNavigationDock._items.indexOf(item)}')),
                            label: Text(item.label),
                          ))
                      .toList(),
                ),
              )
            else
              const SizedBox.shrink(),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: AppMetrics.contentWidth),
                  child: child,
                ),
              ),
            ),
          ],
        );
      });
}

Future<void> showHomeQuickAdd(BuildContext context) async {
  HapticFeedback.lightImpact();
  final action = await showAppBottomSheet<QuickAddAction>(
    context: context,
    builder: (sheetContext) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('إضافة سريعة',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text('اختر العملية، ثم أكمل تفاصيلها',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 18),
            LayoutBuilder(
                builder: (context, constraints) => GridView.count(
                      crossAxisCount: constraints.maxWidth < 340 ? 1 : 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      mainAxisExtent: 94,
                      children: [
                        for (final item in const [
                          (
                            QuickAddAction.note,
                            SolarIconsOutline.notes,
                            'ملاحظة جديدة',
                            'سجّل فكرة أو معلومة بسرعة'
                          ),
                          (
                            QuickAddAction.expense,
                            SolarIconsOutline.billList,
                            'مصروف حساب',
                            'اختر الحساب والقائمة'
                          ),
                          (
                            QuickAddAction.walletExpense,
                            SolarIconsOutline.wallet,
                            'مشتريات المحفظة',
                            'اختر القائمة وأضف العنصر'
                          ),
                          (
                            QuickAddAction.deposit,
                            SolarIconsOutline.banknote,
                            'إيداع المحفظة',
                            'أدخل المبلغ ومصدره'
                          ),
                          (
                            QuickAddAction.advance,
                            SolarIconsOutline.handShake,
                            'سلفة للصندوق',
                            'اختر الحساب وأدخل السلفة'
                          ),
                          (
                            QuickAddAction.account,
                            SolarIconsOutline.homeAdd,
                            'حساب مالي',
                            'إنشاء حساب جديد'
                          ),
                          (
                            QuickAddAction.commitment,
                            SolarIconsOutline.calendar,
                            'دين أو قسط',
                            'اختر النوع وأدخل التفاصيل'
                          ),
                          (
                            QuickAddAction.calculator,
                            SolarIconsOutline.calculator,
                            'الحاسبة',
                            'احسب المبالغ وانسخ النتيجة'
                          ),
                          (
                            QuickAddAction.receipts,
                            SolarIconsOutline.scanner,
                            'فواتير المشتريات',
                            'اختر القائمة لإرفاق أو مسح فاتورة'
                          ),
                        ])
                          _QuickAddTile(
                              icon: item.$2,
                              title: item.$3,
                              subtitle: item.$4,
                              color: AppColors.primary,
                              onTap: () =>
                                  Navigator.pop(sheetContext, item.$1)),
                      ],
                    )),
          ]),
    ),
  );
  if (!context.mounted || action == null) return;
  await runQuickAdd(context, action);
}

class GlassNavigationDock extends StatelessWidget {
  const GlassNavigationDock(
      {super.key,
      required this.selectedIndex,
      required this.onSelected,
      required this.onAdd});
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;
  static const _items = [
    _NavigationItem('الرئيسية', SolarIconsOutline.home2),
    _NavigationItem('الحسابات', SolarIconsOutline.billList),
    _NavigationItem('المحفظة', SolarIconsOutline.wallet),
    _NavigationItem('حسابي', SolarIconsOutline.userRounded),
  ];

  @override
  Widget build(BuildContext context) {
    if (_mobileNavigation) {
      return _MobileNavigationBar(dock: this);
    }
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final scale = MediaQuery.textScalerOf(context).scale(11) / 11;
    final height = 70.0 + ((scale - 1) * 18).clamp(0, 24);
    Widget destination(int index) {
      final item = _items[index];
      final selected = selectedIndex == index;
      final color = selected ? AppColors.primaryLight : AppColors.darkMuted;
      final glowColor = AppColors.brandBlue.withValues(alpha: .72);
      return Expanded(
          child: Semantics(
        key: ValueKey('navigation-tab-$index'),
        button: true,
        selected: selected,
        label: item.label,
        onTap: () => onSelected(index),
        excludeSemantics: true,
        child: InkWell(
          onTap: () => onSelected(index),
          borderRadius: BorderRadius.circular(28),
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(item.icon,
                  key: ValueKey('navigation-icon-$index'),
                  size: 24,
                  color: color,
                  shadows: selected
                      ? [
                          Shadow(
                            color: glowColor,
                            blurRadius: 11,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null),
              const SizedBox(height: 3),
              Flexible(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(item.label,
                          maxLines: 1,
                          style: TextStyle(
                              fontSize: 10,
                              height: 1.25,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              color: color,
                              shadows: selected
                                  ? [
                                      Shadow(
                                        color: glowColor,
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null)))),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                width: selected ? 22 : 5,
                height: 3,
                decoration: BoxDecoration(
                  gradient: selected
                      ? const LinearGradient(
                          colors: [
                            AppColors.primaryLight,
                            AppColors.brandBlue,
                          ],
                        )
                      : null,
                  color: selected ? null : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: glowColor,
                            blurRadius: 9,
                            spreadRadius: 1,
                            offset: const Offset(0, -2),
                          ),
                        ]
                      : null,
                ),
              ),
            ]),
          ),
        ),
      ));
    }

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Container(
        key: const ValueKey('navigation-rail'),
        height: height,
        decoration:
            BoxDecoration(borderRadius: BorderRadius.circular(36), boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: .2),
              blurRadius: 18,
              offset: const Offset(0, 6))
        ]),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(36),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Material(
              color: AppColors.darkSurface.withValues(alpha: .96),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Row(textDirection: TextDirection.rtl, children: [
                  destination(0),
                  destination(1),
                  SizedBox(
                      width: 60,
                      child: Center(
                          child: Semantics(
                        button: true,
                        key: const ValueKey('tour-add'),
                        label: 'إضافة سريعة',
                        onTap: onAdd,
                        excludeSemantics: true,
                        child: SizedBox(
                            width: 48,
                            height: 48,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    AppColors.brandBlue,
                                    AppColors.primaryDark,
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white24,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary
                                        .withValues(alpha: .34),
                                    blurRadius: 14,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                shape: const CircleBorder(),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                    onTap: onAdd,
                                    child: const Icon(Icons.add_rounded,
                                        color: Colors.white, size: 28)),
                              ),
                            )),
                      ))),
                  destination(2),
                  destination(3),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAddTile extends StatelessWidget {
  const _QuickAddTile(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.color,
      required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? .48 : 1,
        child: SoftCard(
          onTap: onTap,
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            IconBadge(icon, color: color, size: 42),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 12.5)),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 9.5,
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant)),
                ])),
          ]),
        ),
      );
}

class _NavigationItem {
  const _NavigationItem(this.label, this.icon);
  final String label;
  final IconData icon;
}
