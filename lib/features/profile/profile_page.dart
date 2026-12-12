import '../notifications/notifications_page.dart';
import '../notes/notes_hub.dart';
import '../../core/widgets/calculator_sheet.dart';
import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/session_controller.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_identity.dart';
import '../../core/widgets/desktop_detail_workspace.dart'
    show isDesktopDashboard;
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';
import 'help_pages.dart';
import 'privacy_page.dart';
import '../reports/reports_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context) {
    const appName = isDesktopDashboard ? desktopAppName : 'صرفيات';
    final session = Get.find<SessionController>();

    final repository = Get.find<AppRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('حسابي')),
      body: Obx(() {
        final profile = session.profile.value;
        if (profile == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 126),
            children: [
              Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                      color: AppColors.navy,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                            color: AppColors.primary.withValues(alpha: .06),
                            blurRadius: 14,
                            offset: const Offset(0, 4))
                      ]),
                  child: Row(children: [
                    UserAvatar(
                        name: profile.name,
                        photoUrl: profile.photoUrl ??
                            repository.currentUser?.photoURL,
                        radius: 38,
                        borderColor: Colors.white,
                        borderWidth: 2.5),
                    const SizedBox(width: 15),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(profile.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 20)),
                          const SizedBox(height: 5),
                          Text(profile.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 11)),
                          const SizedBox(height: 9),
                          Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .14),
                                  borderRadius: BorderRadius.circular(99)),
                              child: Text(
                                  profile.isOwner ? 'مالك حساب' : 'مشارك',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 10)))
                        ]))
                  ])),
              const SizedBox(height: 24),
              if (repository.currentUser?.emailVerified == false) ...[
                SoftCard(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      const Text('تأكيد البريد للمشاركة',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      const Text(
                          'أكد بريدك قبل الوصول إلى الحسابات التي يشاركها الآخرون معك.'),
                      Wrap(spacing: 12, children: [
                        TextButton(
                            onPressed: () async {
                              try {
                                await repository.sendVerificationEmail();
                                showSuccess('أرسلنا رابط التأكيد إلى بريدك');
                              } catch (error) {
                                showFailure(error);
                              }
                            },
                            child: const Text('إرسال رابط التأكيد')),
                        TextButton(
                            onPressed: () async {
                              try {
                                await repository.refreshVerifiedProfile();
                                showSuccess('تم تأكيد البريد');
                              } catch (error) {
                                showFailure(error);
                              }
                            },
                            child: const Text('تحقق مجددًا')),
                      ]),
                    ])),
                const SizedBox(height: 20),
              ],
              const SectionTitle('التقارير المالية'),
              const SizedBox(height: 10),
              SoftCard(
                child: _SettingsTile(
                  icon: SolarIconsOutline.chart,
                  title: 'التقارير والإحصاءات',
                  subtitle: 'ملخص الحساب والتدفقات النقدية والمؤشرات المالية',
                  color: AppColors.primary,
                  onTap: () => Get.to(() => const ReportsPage()),
                ),
              ),
              const SizedBox(height: 24),
              const SectionTitle('أدوات مفيدة'),
              const SizedBox(height: 10),
              SoftCard(
                  child: _SettingsTile(
                icon: SolarIconsOutline.notes,
                title: 'الملاحظات والمهام',
                subtitle: 'أفكارك وتفاصيلك المهمة في مكان واحد',
                color: AppColors.primary,
                onTap: () => Get.to(() => const NotesHub()),
              )),
              const SizedBox(height: 10),
              SoftCard(
                child: _SettingsTile(
                  icon: SolarIconsOutline.calculator,
                  title: 'الحاسبة',
                  subtitle: 'احسب المبالغ والنسب وانسخ النتيجة',
                  color: AppColors.primary,
                  onTap: () => Get.to(() => const CalculatorPage()),
                ),
              ),
              const SizedBox(height: 24),
              const SectionTitle('إعدادات التطبيق'),
              const SizedBox(height: 10),
              SoftCard(
                  child: Column(children: [
                _SettingsTile(
                    icon: SolarIconsOutline.bell,
                    title: 'الإشعارات الذكية',
                    subtitle: 'المهام والديون والأقساط القادمة',
                    color: AppColors.primary,
                    onTap: () => Get.to(() => const NotificationsPage())),
                const Divider(),
                _SettingsTile(
                    icon: SolarIconsOutline.shield,
                    title: 'الخصوصية والأمان',
                    subtitle: 'سياسة الخصوصية وطلب حذف الحساب',
                    color: AppColors.primary,
                    onTap: () =>
                        Get.to(() => PrivacyPage(accountEmail: profile.email))),
              ])),
              const SizedBox(height: 24),
              const SectionTitle('المساعدة والمعلومات'),
              const SizedBox(height: 10),
              SoftCard(
                  child: Column(children: [
                _SettingsTile(
                    icon: SolarIconsOutline.book,
                    title: 'تعليمات التطبيق',
                    subtitle: 'شرح الحسابات والصندوق والقوائم والمحفظة',
                    color: AppColors.primary,
                    onTap: () => Get.to(() => const AppGuidePage())),
                const Divider(),
                _SettingsTile(
                    icon: SolarIconsOutline.questionCircle,
                    title: 'مركز المساعدة',
                    subtitle: 'إجابات عن المزامنة والفواتير والديون',
                    color: AppColors.primary,
                    onTap: () => Get.to(() => const HelpCenterPage())),
                const Divider(),
                _SettingsTile(
                    icon: SolarIconsOutline.share,
                    title: 'مشاركة التطبيق',
                    subtitle: 'قريبًا • رابط المتجر عند النشر',
                    color: AppColors.primary,
                    onTap: () => Get.snackbar('مشاركة التطبيق',
                        'سيظهر رابط المشاركة هنا فور نشر التطبيق في المتجر.',
                        snackPosition: SnackPosition.BOTTOM)),
                const Divider(),
                _SettingsTile(
                    icon: SolarIconsOutline.infoCircle,
                    title: 'عن $appName',
                    subtitle: 'الإصدار 2.4.1 • إدارة مالية عربية',
                    color: AppColors.primary,
                    onTap: () => showAboutDialog(
                        context: context,
                        applicationName: appName,
                        applicationVersion: '2.4.1',
                        applicationLegalese:
                            'uxmohamed • uxmohamed0@gmail.com')),
              ])),
              const SizedBox(height: 22),
              OutlinedButton.icon(
                  onPressed: () async {
                    final confirmed = await confirmAction(
                        title: 'تسجيل الخروج؟',
                        message:
                            'ستحتاج إلى تسجيل الدخول مرة أخرى للوصول إلى بياناتك.',
                        confirmLabel: 'تسجيل الخروج');
                    if (confirmed) await session.logout();
                  },
                  icon: const Icon(SolarIconsOutline.logout,
                      color: AppColors.danger),
                  label: const Text('تسجيل الخروج',
                      style: TextStyle(color: AppColors.danger)),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 56),
                      side: BorderSide(
                          color: AppColors.danger.withValues(alpha: .4)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18)))),
            ]);
      }),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.color,
      this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: IconBadge(icon, color: color, size: 45),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11)),
      trailing: const Icon(SolarIconsOutline.altArrowLeft));
}
