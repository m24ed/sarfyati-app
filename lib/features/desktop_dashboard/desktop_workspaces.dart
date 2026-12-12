import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/controllers/session_controller.dart';
import '../../core/models/personal_planner.dart';
import '../../core/models/shared_savings.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/desktop_glass.dart';
import '../accounts/accounts_page.dart';
import '../accounts/account_detail_page.dart';
import '../accounts/desktop_account_grid.dart';
import '../clients/clients_page.dart';
import '../commitments/commitments_page.dart';
import '../home/quick_add_flow.dart';
import '../notes/notes_hub.dart';
import '../notifications/notifications_page.dart';
import '../planner/planner_page.dart';
import '../reports/expense_summary_page.dart';
import '../savings/shared_savings_page.dart';
import '../wallet/presentation/desktop_wallet_purchase_lists.dart';
import '../wallet/wallet_page.dart';
import '../wallet/wallet_planning_tab.dart';
import 'activity_journal.dart';
import 'dashboard_activity.dart';
import 'dashboard_style.dart';
import 'desktop_account_fund.dart';
import 'desktop_navigation.dart';
import 'desktop_planning_summary.dart';

class DesktopWorkspace extends StatelessWidget {
  const DesktopWorkspace(this.section, this.data,
      {super.key, required this.session});
  final DesktopSection section;
  final DashboardSnapshot data;
  final SessionController session;

  @override
  Widget build(BuildContext context) {
    Widget button(String label, IconData icon, VoidCallback action) =>
        OutlinedButton.icon(
            onPressed: action, icon: Icon(icon, size: 18), label: Text(label));
    Widget open(String label, IconData icon, Widget Function() page) =>
        button(label, icon, () => Get.to(page));
    Widget actions(List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Wrap(spacing: 10, runSpacing: 8, children: children));
    List<Widget> contents() => switch (section) {
          DesktopSection.accounts => [
              actions([
                button('حساب جديد', Icons.add,
                    () => runQuickAdd(context, QuickAddAction.account)),
                open('إدارة الحسابات', Icons.folder_open,
                    () => const AccountsPage()),
                open('العملاء', Icons.people_outline, () => const ClientsPage())
              ]),
              Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1320),
                  child: DesktopAccountFund(data, session: session),
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text('الحسابات المالية',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              if (data.accounts.isEmpty)
                const DesktopEmptyPanel(
                  icon: Icons.business_outlined,
                  title: 'لا توجد حسابات بعد',
                  message: 'أضف حسابًا ماليًا لعرض تفاصيله هنا.',
                )
              else
                DesktopAccountGrid(cards: [
                  for (final group in data.accounts)
                    AccountSummaryCard(
                      key: ValueKey(group.account.id),
                      account: group.account,
                      currentUserUid: data.uid,
                      repository: session.repository,
                      archived: group.account.archived,
                      desktop: true,
                      onTap: () {
                        session.chooseAccount(group.account);
                        Get.to(() => AccountDetailPage(account: group.account));
                      },
                    ),
                ]),
            ],
          DesktopSection.wallet => [
              actions([
                button('إيداع', Icons.add,
                    () => runQuickAdd(context, QuickAddAction.deposit)),
                button('شراء', Icons.shopping_bag_outlined,
                    () => runQuickAdd(context, QuickAddAction.walletExpense)),
                open('إدارة المحفظة والتحويلات', Icons.swap_horiz,
                    () => const HomeWalletPage())
              ]),
              AmountCard('رصيد المحفظة الشخصية', data.walletBalance,
                  Icons.account_balance_wallet_outlined, DeskColors.brand),
              const SizedBox(height: 14),
              LayoutBuilder(builder: (context, box) {
                final wide = box.maxWidth >= 1000;
                return Flex(
                  direction: wide ? Axis.horizontal : Axis.vertical,
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: wide
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: wide ? 348 : null,
                      child: DesktopWalletPurchaseLists(
                        key: ValueKey(data.uid),
                        repository: session.repository,
                      ),
                    ),
                    SizedBox(width: wide ? 14 : 0, height: wide ? 0 : 14),
                    Flexible(
                      flex: wide ? 1 : 0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                                start: 4, bottom: 10),
                            child: Text('حركات المحفظة',
                                style: Theme.of(context).textTheme.titleMedium),
                          ),
                          ActivityJournal(data.walletEntries),
                        ],
                      ),
                    ),
                  ],
                );
              }),
            ],
          DesktopSection.commitments => [
              actions([
                button('التزام جديد', Icons.add,
                    () => runQuickAdd(context, QuickAddAction.commitment)),
                open('إدارة الالتزامات والتسديد', Icons.edit_calendar_outlined,
                    () => const CommitmentsPage())
              ]),
              MetricGrid([
                AmountCard('ديون متبقية عليّ', data.owed, Icons.call_made,
                    DeskColors.coral),
                AmountCard('ديون متبقية لي', data.receivable,
                    Icons.call_received, DeskColors.income),
                AmountCard('أقساط متبقية', data.installments, Icons.date_range,
                    DeskColors.gold)
              ]),
              const SizedBox(height: 14),
              ActivityJournal(
                  data.entries.where((e) => e.scope == 'commitments').toList())
            ],
          DesktopSection.savings => [
              actions([
                open('إدارة الحصالات والمساهمات', Icons.savings_outlined,
                    () => const SharedSavingsPage())
              ]),
              DeskPanel(
                  child: Column(children: [
                if (data.jars.isEmpty) const Text('لا توجد حصالات بعد'),
                for (final g in data.jars)
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(g.jar.title),
                      subtitle: Text(
                          'المساهمات ${formatAmount(savingsTotal(g.contributions) / 100)}'),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () =>
                          Get.to(() => SavingsDetailPage(id: g.jar.id))),
              ])),
              const SizedBox(height: 14),
              ActivityJournal(data.entries
                  .where((e) => e.kind == ActivityKind.saving)
                  .toList())
            ],
          DesktopSection.tools => [
              DeskPanel(
                  child: actions([
                open('تقرير الصرفيات', Icons.assessment_outlined,
                    () => const ExpenseSummaryPage()),
                open(
                    'الميزانيات',
                    Icons.pie_chart_outline,
                    () => const FinancialPlanningPage(
                        section: PlanningSection.budget)),
                open(
                    'العمليات الدورية',
                    Icons.repeat,
                    () => const FinancialPlanningPage(
                        section: PlanningSection.recurring)),
                open('الأهداف', Icons.flag_outlined,
                    () => const PlannerPage(kind: PlannerKind.goal)),
                open('التحديات', Icons.emoji_events_outlined,
                    () => const PlannerPage(kind: PlannerKind.challenge)),
                open('الملاحظات والمهام', Icons.note_alt_outlined,
                    () => const NotesHub()),
                open('الإشعارات', Icons.notifications_outlined,
                    () => const NotificationsPage()),
              ])),
              const SizedBox(height: 14),
              DesktopPlanningSummary(session.repository)
            ],
          _ => [],
        };
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: contents());
  }
}
