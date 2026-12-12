import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/controllers/session_controller.dart';
import '../../core/models/domain_models.dart';
import '../../data/app_repository.dart';
import '../home/quick_add_flow.dart';
import '../profile/profile_page.dart';
import 'activity_journal.dart';
import 'dashboard_activity.dart';
import 'dashboard_feed.dart';
import 'dashboard_overview.dart';
import 'dashboard_style.dart';
import 'desktop_account_fund.dart';
import '../../core/theme/app_theme.dart';
import 'desktop_navigation.dart';
import 'desktop_toolbar.dart';
import 'desktop_workspaces.dart';
import '../../core/widgets/desktop_glass.dart';
import '../../core/widgets/desktop_motion.dart';

class DesktopDashboardPage extends StatelessWidget {
  const DesktopDashboardPage(
      {super.key, required this.session, required this.repository});
  final SessionController session;
  final AppRepository repository;
  @override
  Widget build(BuildContext context) => Obx(() {
        final profile = session.profile.value;
        if (profile == null || repository.currentUser?.uid != profile.uid) {
          return const Center(child: CircularProgressIndicator());
        }
        final user = repository.currentUser!;
        return _DesktopWindow(
            key: ValueKey((
              profile.uid,
              profile.email,
              profile.accountIds.join('/'),
              user.emailVerified
            )),
            profile: profile,
            session: session,
            repository: repository);
      });
}

class _DesktopWindow extends StatefulWidget {
  const _DesktopWindow(
      {super.key,
      required this.profile,
      required this.session,
      required this.repository});
  final AppUserProfile profile;
  final SessionController session;
  final AppRepository repository;
  @override
  State<_DesktopWindow> createState() => _DesktopWindowState();
}

class _DesktopWindowState extends State<_DesktopWindow> {
  DesktopSection section = DesktopSection.overview;
  late Stream<DashboardSnapshot?> stream =
      DashboardFeed(widget.repository).watch(widget.profile);
  int attempt = 0;
  bool navigationExpanded = false;
  final journalSearch = FocusNode();
  void select(DesktopSection value) => setState(() => section = value);
  void search() {
    select(DesktopSection.journal);
    journalSearch.requestFocus();
  }

  @override
  void dispose() {
    journalSearch.dispose();
    super.dispose();
  }

  void retry() => setState(() {
        stream = DashboardFeed(widget.repository).watch(widget.profile);
        attempt++;
      });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.dark,
      child: Scaffold(
        backgroundColor: DeskColors.canvas,
        body: DesktopCanvas(
            child: SafeArea(child: LayoutBuilder(builder: (context, box) {
          final compact = box.maxWidth < 640;
          return Padding(
            padding:
                EdgeInsets.fromLTRB(compact ? 8 : 20, 8, compact ? 8 : 20, 12),
            child: Column(children: [
              DesktopGlass(
                frosted: true,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: DesktopToolbar(
                  userName: widget.profile.name,
                  onProfile: () => Get.to(() => const ProfilePage()),
                  onSearch: search,
                ),
              ),
              const SizedBox(height: 7),
              Expanded(
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DesktopNavigation(
                        section: section,
                        onSelect: select,
                        expanded: !compact && navigationExpanded,
                        onToggle: compact
                            ? null
                            : () => setState(
                                () => navigationExpanded = !navigationExpanded),
                      ),
                      SizedBox(width: compact ? 7 : 12),
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: AlignmentDirectional.topStart,
                              end: AlignmentDirectional.bottomEnd,
                              colors: [
                                Color.alphaBlend(
                                    AppColors.headerGlow.withValues(alpha: .30),
                                    DeskColors.canvas),
                                DeskColors.canvas,
                              ],
                              stops: const [0, .62],
                            ),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: DeskColors.line),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: _sectionBody(compact),
                          ),
                        ),
                      ),
                    ]),
              ),
            ]),
          );
        }))),
      ),
    );
  }

  Widget _sectionBody(bool compact) => StreamBuilder<DashboardSnapshot?>(
        key: ValueKey(attempt),
        stream: stream,
        builder: (context, snapshot) {
          final data = snapshot.data;
          return DesktopSectionEntrance(
            key: ValueKey(section),
            child: ListView(
              key: PageStorageKey(section),
              padding: EdgeInsets.all(compact ? 10 : 18),
              children: [
                if (section != DesktopSection.overview ||
                    data == null ||
                    snapshot.hasError)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Text(section.label,
                            style: Theme.of(context).textTheme.headlineSmall),
                        const _NewOperation(),
                      ],
                    ),
                  ),
                if (snapshot.hasError)
                  Center(
                      child: Column(children: [
                    const Icon(Icons.cloud_off_outlined,
                        color: DeskColors.gold),
                    const Text(
                        'تعذر تحميل البيانات. تحقق من الاتصال وصلاحيات الحساب.'),
                    TextButton(
                        onPressed: retry, child: const Text('إعادة المحاولة')),
                  ]))
                else if (data == null)
                  const Padding(
                    padding: EdgeInsets.all(30),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  switch (section) {
                    DesktopSection.overview => DashboardOverview(
                        data,
                        fundPanel:
                            DesktopAccountFund(data, session: widget.session),
                        primaryAction: const _NewOperation(),
                        onDeposit: () =>
                            runQuickAdd(context, QuickAddAction.deposit),
                        onWallet: () => select(DesktopSection.wallet),
                        onAccounts: () => select(DesktopSection.accounts),
                        onJournal: () => select(DesktopSection.journal),
                      ),
                    DesktopSection.journal =>
                      ActivityJournal(data.entries, searchFocus: journalSearch),
                    _ =>
                      DesktopWorkspace(section, data, session: widget.session),
                  },
              ],
            ),
          );
        },
      );
}

class _NewOperation extends StatelessWidget {
  const _NewOperation();
  @override
  Widget build(BuildContext context) => MenuAnchor(
          builder: (context, controller, child) => FilledButton.icon(
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('عملية جديدة')),
          menuChildren: [
            for (final entry in const [
              (
                QuickAddAction.expense,
                'مصروف حساب',
                Icons.receipt_long_outlined
              ),
              (
                QuickAddAction.walletExpense,
                'شراء من المحفظة',
                Icons.shopping_bag_outlined
              ),
              (
                QuickAddAction.deposit,
                'إيداع في المحفظة',
                Icons.account_balance_wallet_outlined
              ),
              (
                QuickAddAction.advance,
                'سلفة للصندوق',
                Icons.account_balance_outlined
              ),
              (
                QuickAddAction.commitment,
                'دين أو قسط',
                Icons.calendar_month_outlined
              ),
              (QuickAddAction.account, 'حساب مالي', Icons.folder_open),
              (
                QuickAddAction.receipts,
                'فواتير المشتريات',
                Icons.document_scanner_outlined
              ),
              (QuickAddAction.note, 'ملاحظة', Icons.note_outlined),
              (QuickAddAction.calculator, 'الحاسبة', Icons.calculate_outlined),
            ])
              MenuItemButton(
                  leadingIcon: Icon(entry.$3, size: 18),
                  onPressed: () => runQuickAdd(context, entry.$1),
                  child: Text(entry.$2)),
          ]);
}
