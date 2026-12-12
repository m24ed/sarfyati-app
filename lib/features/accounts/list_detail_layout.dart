import 'package:flutter/foundation.dart';
import 'mobile_account_tabs.dart';
import '../../core/widgets/desktop_detail_workspace.dart';
import '../../core/widgets/financial_detail.dart';
import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';

bool get usesMobileListLayout =>
    !kIsWeb &&
    !isDesktopDashboard &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Collapsing summary, persistent tabs and a safe-area action dock.
class ListDetailLayout extends StatelessWidget {
  const ListDetailLayout(
      {super.key,
      required this.title,
      required this.summary,
      required this.controller,
      required this.tabLabels,
      required this.pages,
      this.participants,
      this.onAddExpense,
      this.onAddImage,
      this.onScan,
      this.busy = false,
      this.tone = FinancialDetailTone.list});
  final FinancialDetailTone tone;
  final String title;
  final Widget summary;
  final TabController controller;
  final List<String> tabLabels;
  final List<Widget> pages;
  final VoidCallback? onAddExpense, onAddImage, onScan;
  final bool busy;
  final Widget? participants;

  @override
  Widget build(BuildContext context) => isDesktopDashboard
      ? DesktopDetailWorkspace(
          title: title,
          section: 'تفاصيل القائمة',
          labels: tabLabels,
          controller: controller,
          summary: summary,
          actions: [
              if (onAddExpense != null)
                FilledButton.icon(
                    onPressed: busy ? null : onAddExpense,
                    icon: const Icon(Icons.add),
                    label: const Text('إضافة مصروف')),
              if (onAddImage != null)
                OutlinedButton.icon(
                    onPressed: busy ? null : onAddImage,
                    icon: const Icon(Icons.image_outlined),
                    label: const Text('إضافة صورة'))
            ],
          pages: [
              for (final (i, page) in pages.indexed)
                _KeepListTab(
                    child: ListView(
                        key: PageStorageKey('desktop-list-$i'),
                        padding: const EdgeInsets.all(16),
                        children: [page]))
            ])
      : DefaultTabController(
          length: tabLabels.length,
          child: FinancialDetailScaffold(
            tone: tone,
            appBar: AppBar(
                toolbarHeight: participants == null ? null : 48,
                title:
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                actions: [
                  if (participants != null)
                    IconButton(
                        tooltip: 'العملاء المضافون',
                        icon: const Icon(SolarIconsOutline.userId),
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => FinancialDetailScaffold(
                                    tone: tone,
                                    appBar: AppBar(
                                        title: const Text('العملاء المضافون')),
                                    body: SafeArea(
                                        child: ListView(
                                            padding: const EdgeInsets.all(16),
                                            children: [participants!]))))))
                ]),
            body: NestedScrollView(
              headerSliverBuilder: (context, innerScrolled) => [
                SliverToBoxAdapter(
                    child: Padding(
                        padding: participants == null
                            ? const EdgeInsets.fromLTRB(20, 8, 20, 16)
                            : const EdgeInsets.symmetric(horizontal: 18),
                        child: summary)),
                SliverPersistentHeader(
                    pinned: true,
                    delegate:
                        _ListTabs(controller, tabLabels, participants != null)),
              ],
              body: TabBarView(controller: controller, children: [
                for (var i = 0; i < pages.length; i++)
                  _KeepListTab(
                      child: ListView(
                          key: PageStorageKey('list-detail-tab-$i'),
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                          children: [pages[i]])),
              ]),
            ),
            bottomNavigationBar:
                onAddExpense == null && onAddImage == null && onScan == null
                    ? null
                    : SafeArea(
                        top: false,
                        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                              color: AppColors.darkSurface,
                              borderRadius: BorderRadius.circular(32),
                              border: Border.all(color: AppColors.darkBorder)),
                          child: Row(children: [
                            Expanded(
                                child: _DockAction(
                                    label: 'إضافة مصروف',
                                    icon: SolarIconsOutline.addCircle,
                                    onTap: busy ? null : onAddExpense)),
                            Expanded(
                                child: _DockAction(
                                    label: 'مسح فاتورة',
                                    icon: SolarIconsOutline.scanner,
                                    onTap: busy ? null : onScan,
                                    primary: true)),
                            Expanded(
                                child: _DockAction(
                                    label: 'إضافة صورة',
                                    icon: SolarIconsOutline.galleryAdd,
                                    onTap: busy ? null : onAddImage)),
                          ]),
                        ),
                      ),
          ),
        );
}

class _ListTabs extends SliverPersistentHeaderDelegate {
  _ListTabs(this.controller, this.labels, this.compact);
  final bool compact;
  final TabController controller;
  final List<String> labels;
  @override
  double get minExtent => compact ? 56 : 70;
  @override
  double get maxExtent => compact ? 56 : 70;
  @override
  Widget build(
          BuildContext context, double shrinkOffset, bool overlapsContent) =>
      Padding(
        padding: compact
            ? const EdgeInsets.fromLTRB(16, 6, 16, 4)
            : const EdgeInsets.fromLTRB(20, 4, 20, 12),
        child: compact
            ? MobileAccountTabs(labels: labels, controller: controller)
            : AppSegmentedTabBar(
                controller: controller, isScrollable: true, labels: labels),
      );
  @override
  bool shouldRebuild(_ListTabs oldDelegate) =>
      controller != oldDelegate.controller || labels != oldDelegate.labels;
}

class _KeepListTab extends StatefulWidget {
  const _KeepListTab({required this.child});
  final Widget child;
  @override
  State<_KeepListTab> createState() => _KeepListTabState();
}

class _KeepListTabState extends State<_KeepListTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _DockAction extends StatelessWidget {
  const _DockAction(
      {required this.label,
      required this.icon,
      this.onTap,
      this.primary = false});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onTap != null,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: primary
                          ? (onTap == null
                              ? AppColors.darkBorder
                              : AppColors.primary)
                          : Colors.transparent),
                  child: Icon(icon,
                      size: 23,
                      color: onTap == null
                          ? Colors.white38
                          : (primary ? Colors.white : AppColors.primaryLight))),
              const SizedBox(height: 3),
              Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 11,
                      color: onTap == null ? Colors.white38 : Colors.white,
                      fontWeight: FontWeight.w500)),
            ]),
          ),
        ),
      );
}
