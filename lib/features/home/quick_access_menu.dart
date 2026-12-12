import '../notifications/notifications_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/calculator_sheet.dart';
import '../../core/widgets/ui_kit.dart';
import '../dashboard/home_finance_tools.dart';
import '../profile/help_pages.dart';
import 'home_shell.dart';

class QuickAccessMenu extends StatelessWidget {
  const QuickAccessMenu(
      {super.key, required this.navigation, required this.close});
  final HomeNavigationController navigation;
  final VoidCallback close;

  @override
  Widget build(BuildContext context) {
    void select(VoidCallback action) {
      close();
      action();
    }

    Widget item(String title, IconData icon, VoidCallback action,
            {bool selected = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: ListTile(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            selected: selected,
            selectedTileColor: AppColors.primary.withValues(alpha: .22),
            selectedColor: Colors.white,
            iconColor: AppColors.primaryLight,
            textColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: Icon(icon, size: 22),
            title: Text(title,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            onTap: () => select(action),
          ),
        );

    Widget heading(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(12, 22, 12, 10),
          child: Text(title,
              style:
                  const TextStyle(color: AppColors.primaryLight, fontSize: 12)),
        );

    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Row(children: [
                const Expanded(
                    child: Text('الوصول السريع',
                        style: TextStyle(color: Colors.white70, fontSize: 12))),
                IconButton.outlined(
                  tooltip: 'إغلاق القائمة',
                  onPressed: close,
                  icon: const Icon(Icons.arrow_forward_rounded,
                      color: Colors.white),
                ),
              ]),
              const SizedBox(height: 18),
              Obx(() {
                final profile = Get.find<SessionController>().profile.value;
                return Semantics(
                  button: true,
                  label: 'حسابي',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => select(() => navigation.open(3)),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            UserAvatar(
                                name: profile?.name ?? '',
                                photoUrl: profile?.photoUrl,
                                radius: 34,
                                borderColor: AppColors.primaryLight,
                                borderWidth: 2),
                            const SizedBox(height: 16),
                            const Text('أهلًا بك',
                                style: TextStyle(
                                    color: AppColors.primaryLight,
                                    fontSize: 12)),
                            const SizedBox(height: 4),
                            Text(profile?.name ?? 'حسابي',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800)),
                          ]),
                    ),
                  ),
                );
              }),
              heading('صفحاتك'),
              for (final entry in const [
                ('الرئيسية', SolarIconsOutline.home2),
                ('الحسابات', SolarIconsOutline.billList),
                ('المحفظة', SolarIconsOutline.wallet),
                ('حسابي', SolarIconsOutline.userRounded),
              ].indexed)
                item(entry.$2.$1, entry.$2.$2, () => navigation.open(entry.$1),
                    selected: navigation.index.value == entry.$1),
              heading('اختصاراتك السريعة'),
              item('إضافة سريعة', SolarIconsOutline.addCircle,
                  () => showHomeQuickAdd(context)),
              for (final entry in const [
                ('الميزانية', SolarIconsOutline.wallet, HomeFinanceTool.budget),
                (
                  'الالتزامات المتكررة',
                  SolarIconsOutline.calendar,
                  HomeFinanceTool.recurring
                ),
                ('الديون', SolarIconsOutline.billList, HomeFinanceTool.debt),
                (
                  'الأقساط',
                  SolarIconsOutline.calendar,
                  HomeFinanceTool.installment
                ),
                ('السلف', SolarIconsOutline.handShake, HomeFinanceTool.advance),
                ('الأهداف', SolarIconsOutline.chart, HomeFinanceTool.goals),
                (
                  'التحديات',
                  SolarIconsOutline.chart,
                  HomeFinanceTool.challenges
                ),
                ('الجمعيات', SolarIconsOutline.wallet, HomeFinanceTool.savings),
                (
                  'الملاحظات والمهام',
                  SolarIconsOutline.notes,
                  HomeFinanceTool.notes
                ),
                (
                  'التقارير والإحصاءات',
                  SolarIconsOutline.chart,
                  HomeFinanceTool.reports
                ),
              ])
                item(entry.$1, entry.$2,
                    () => navigation.openFinanceTool(entry.$3)),
              item('العملاء', SolarIconsOutline.userRounded,
                  navigation.openClients),
              item('الحاسبة', SolarIconsOutline.calculator,
                  () => Get.to(() => const CalculatorPage())),
              heading('الإعدادات والمساعدة'),
              item('الإشعارات الذكية', SolarIconsOutline.bell,
                  () => Get.to(() => const NotificationsPage())),
              item(
                  'الخصوصية والأمان',
                  SolarIconsOutline.shield,
                  () => Get.snackbar('الخصوصية',
                      'المحفظة والميزانيات شخصية، وبيانات الحسابات تخضع لصلاحيات العضوية.',
                      snackPosition: SnackPosition.BOTTOM)),
              item('تعليمات التطبيق', SolarIconsOutline.book,
                  () => Get.to(() => const AppGuidePage())),
              item('مركز المساعدة', SolarIconsOutline.questionCircle,
                  () => Get.to(() => const HelpCenterPage())),
              item(
                  'مشاركة التطبيق',
                  SolarIconsOutline.share,
                  () => Get.snackbar('مشاركة التطبيق',
                      'سيظهر رابط المشاركة هنا فور نشر التطبيق في المتجر.',
                      snackPosition: SnackPosition.BOTTOM)),
              item(
                  'عن صرفياتي',
                  SolarIconsOutline.infoCircle,
                  () => showAboutDialog(
                      context: context,
                      applicationName: 'صرفياتي',
                      applicationVersion: '2.2.0',
                      applicationLegalese:
                          'إدارة حساباتك وصرفياتك ومحفظتك بأمان.')),
              const SizedBox(height: 12),
              const Divider(color: Colors.white12),
              item('تسجيل الخروج', SolarIconsOutline.logout, () async {
                final confirmed = await confirmAction(
                    title: 'تسجيل الخروج؟',
                    message:
                        'ستحتاج إلى تسجيل الدخول مرة أخرى للوصول إلى بياناتك.',
                    confirmLabel: 'تسجيل الخروج');
                if (confirmed) await Get.find<SessionController>().logout();
              }),
            ],
          ),
        ),
      ),
    );
  }
}
