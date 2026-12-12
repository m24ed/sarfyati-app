import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:solar_icons/solar_icons.dart';
import '../../core/models/personal_planner.dart';
import '../../core/services/task_reminders.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/financial_detail.dart';
import '../../core/widgets/ui_kit.dart';
import '../planner/planner_page.dart';
import '../commitments/commitments_page.dart';
import 'notifications_controller.dart';

class NotificationsBell extends StatelessWidget {
  const NotificationsBell({super.key});
  @override
  Widget build(BuildContext context) {
    Widget button(int count) => Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        child: IconButton(
            tooltip: count > 0 ? 'الإشعارات، $count غير مقروءة' : 'الإشعارات',
            style: IconButton.styleFrom(
                minimumSize: const Size(44, 44),
                backgroundColor: Colors.white.withValues(alpha: .16),
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white38)),
            onPressed: () => Get.to(() => const NotificationsPage()),
            icon: const Icon(SolarIconsOutline.bell, size: 24)));
    if (!Get.isRegistered<NotificationsController>()) return button(0);
    return Obx(() => button(Get.find<NotificationsController>().unreadCount));
  }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool unreadOnly = false;
  bool enabling = false;
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<NotificationsController>();
    return FinancialDetailScaffold(
      tone: FinancialDetailTone.account,
      appBar: AppBar(title: const Text('الإشعارات'), actions: [
        IconButton(
            tooltip: 'تحديد الكل كمقروء',
            icon: const Icon(SolarIconsOutline.checkCircle),
            onPressed: () =>
                controller.markRead(controller.items.map((n) => n.id)))
      ]),
      body: SafeArea(
          top: false,
          child: Column(children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('كل ما يحتاج انتباهك',
                          style: TextStyle(
                              fontSize: 24, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      const Text(
                          'تذكيرات المهام واستحقاقات الأيام الثلاثة القادمة والمتأخرة.',
                          style: TextStyle(color: Colors.white70, height: 1.6)),
                      const SizedBox(height: 14),
                      Obx(() => Wrap(spacing: 8, children: [
                            ChoiceChip(
                                label: const Text('الكل'),
                                selected: !unreadOnly,
                                onSelected: (_) =>
                                    setState(() => unreadOnly = false)),
                            ChoiceChip(
                                label: Text(
                                    'غير المقروءة (${controller.unreadCount})'),
                                selected: unreadOnly,
                                onSelected: (_) =>
                                    setState(() => unreadOnly = true))
                          ])),
                    ])),
            Expanded(child: Obx(() {
              final notices = controller.items
                  .where(
                      (n) => !unreadOnly || !controller.readIds.contains(n.id))
                  .toList();
              if (controller.loading.value && notices.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              return Column(children: [
                if (controller.failed.value)
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(children: [
                        const Expanded(
                            child: Text('تعذر تحديث بعض الإشعارات.')),
                        TextButton(
                            onPressed: controller.retry,
                            child: const Text('إعادة المحاولة'))
                      ])),
                Expanded(
                    child: notices.isEmpty
                        ? Center(
                            child: SingleChildScrollView(
                                child: EmptyState(
                                    icon: SolarIconsOutline.bell,
                                    title: unreadOnly
                                        ? 'أنت متابع كل شيء'
                                        : 'لا توجد إشعارات حاليًا',
                                    message: unreadOnly
                                        ? 'قرأت جميع التنبيهات المتاحة.'
                                        : 'ستظهر تذكيراتك واستحقاقاتك هنا عند اقتراب موعدها.')))
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            itemCount: notices.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final n = notices[index];
                              final unread = !controller.readIds.contains(n.id);
                              final icon = switch (n.kind) {
                                NoticeKind.task => SolarIconsOutline.calendar,
                                NoticeKind.debt => SolarIconsOutline.handShake,
                                NoticeKind.installment =>
                                  SolarIconsOutline.wallet
                              };
                              return Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                      borderRadius: BorderRadius.circular(24),
                                      onTap: () {
                                        controller.markRead([n.id]);
                                        if (n.kind == NoticeKind.task) {
                                          Get.to(() => const PlannerPage(
                                              kind: PlannerKind.task));
                                        } else {
                                          Get.to(() => const CommitmentsPage());
                                        }
                                      },
                                      child: Container(
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(24),
                                              border: Border.all(
                                                  color: unread
                                                      ? AppColors.primary
                                                          .withValues(alpha: .5)
                                                      : Colors.white12),
                                              gradient: LinearGradient(
                                                  begin: Alignment.topRight,
                                                  end: Alignment.bottomLeft,
                                                  colors: [
                                                    unread
                                                        ? AppColors.primary
                                                            .withValues(
                                                                alpha: .20)
                                                        : const Color(
                                                            0xFF20232E),
                                                    const Color(0xFF17191F)
                                                  ])),
                                          child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                IconBadge(icon, size: 46),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                    child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                      Text(n.title,
                                                          style: const TextStyle(
                                                              fontSize: 15,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700)),
                                                      const SizedBox(height: 5),
                                                      Text(n.body,
                                                          style: const TextStyle(
                                                              color: Colors
                                                                  .white70,
                                                              height: 1.6,
                                                              fontSize: 12)),
                                                      const SizedBox(height: 8),
                                                      Text(formatDate(n.date),
                                                          style: const TextStyle(
                                                              color: AppColors
                                                                  .primaryLight,
                                                              fontSize: 11))
                                                    ])),
                                                if (unread)
                                                  Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                              top: 6, right: 8),
                                                      child: Container(
                                                          width: 7,
                                                          height: 7,
                                                          decoration:
                                                              const BoxDecoration(
                                                                  color: AppColors
                                                                      .primary,
                                                                  shape: BoxShape
                                                                      .circle)))
                                              ]))));
                            })),
              ]);
            })),
            Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: OutlinedButton.icon(
                    icon: const Icon(SolarIconsOutline.bell),
                    label: Text(enabling
                        ? 'جارٍ التحقق…'
                        : 'السماح بتذكيرات المهام على الهاتف'),
                    onPressed: enabling
                        ? null
                        : () async {
                            setState(() => enabling = true);
                            final allowed =
                                await TaskReminders.requestPermission();
                            if (!mounted || !context.mounted) return;
                            setState(() => enabling = false);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text(allowed
                                    ? 'تم السماح بالتذكيرات. حدد موعد التذكير داخل المهمة.'
                                    : 'الإشعارات غير مفعّلة. يمكنك السماح بها من إعدادات الهاتف.')));
                          })),
          ])),
    );
  }
}
