import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'desktop_glass.dart';
import 'desktop_motion.dart';

const isDesktopDashboard = bool.fromEnvironment('SARFIYAT_DESKTOP');

class DesktopDetailWorkspace extends StatelessWidget {
  const DesktopDetailWorkspace({
    super.key,
    required this.title,
    required this.section,
    required this.labels,
    required this.pages,
    this.controller,
    this.summary,
    this.actions = const [],
  });
  final String title, section;
  final List<String> labels;
  final List<Widget> pages, actions;
  final Widget? summary;
  final TabController? controller;

  @override
  Widget build(BuildContext context) {
    final tabs = controller ?? DefaultTabController.of(context);
    return DesktopFeaturePage(
      title: title,
      section: section,
      actions: actions,
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 880;
        return ListenableBuilder(
            listenable: tabs,
            builder: (context, _) {
              final content = DesktopGlass(
                child: TabBarView(controller: tabs, children: pages),
              );
              if (!wide) {
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (summary != null)
                        DesktopGlass(
                          radius: 16,
                          child: ExpansionTile(
                              title: const Text('الملخص المالي'),
                              children: [summary!]),
                        ),
                      if (labels.length > 1)
                        TabBar(
                            controller: tabs,
                            isScrollable: true,
                            tabAlignment: TabAlignment.start,
                            tabs: [
                              for (final label in labels) Tab(text: label)
                            ]),
                      const SizedBox(height: 12),
                      Expanded(child: content),
                    ]);
              }
              return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 246,
                      child: DesktopGlass(
                        frosted: true,
                        padding: const EdgeInsets.all(10),
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            if (labels.length > 1)
                              for (final (index, label) in labels.indexed)
                                AnimatedContainer(
                                  duration: desktopMotionDuration(
                                      context, desktopFeedback),
                                  curve: Curves.easeOutCubic,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    color: AppColors.primaryLight.withValues(
                                        alpha: index == tabs.index ? .12 : 0),
                                  ),
                                  child: Material(
                                    type: MaterialType.transparency,
                                    child: ListTile(
                                      dense: true,
                                      selected: index == tabs.index,
                                      selectedColor: AppColors.primaryLight,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                      title: Text(label),
                                      trailing: Icon(
                                          index == tabs.index
                                              ? Icons.circle
                                              : Icons.chevron_left,
                                          size: index == tabs.index ? 7 : 16),
                                      onTap: () => tabs.animateTo(
                                        index,
                                        duration: desktopMotionDuration(
                                            context, desktopNavigation),
                                        curve: Curves.easeOutCubic,
                                      ),
                                    ),
                                  ),
                                ),
                            if (summary != null) ...[
                              if (labels.length > 1) const Divider(height: 22),
                              summary!,
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: SizedBox.expand(child: content)),
                  ]);
            });
      }),
    );
  }
}

/// Browser-independent shell used by Windows detail routes and management pages.
class DesktopFeaturePage extends StatelessWidget {
  const DesktopFeaturePage({
    super.key,
    required this.title,
    required this.section,
    required this.body,
    this.actions = const [],
  });

  final String title, section;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.darkBackground,
        body: DesktopCanvas(
          child: SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              final margin = box.maxWidth < 650 ? 10.0 : 20.0;
              return Padding(
                padding: EdgeInsets.all(margin),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DesktopGlass(
                        frosted: true,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        child: Row(children: [
                          BackButton(
                              onPressed: () => Navigator.maybePop(context)),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(section,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: AppColors.primaryLight,
                                        fontSize: 12)),
                                Text(title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700)),
                              ])),
                          if (actions.isNotEmpty && box.maxWidth >= 790) ...[
                            const SizedBox(width: 10),
                            Wrap(
                                spacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: actions),
                          ],
                        ]),
                      ),
                      if (actions.isNotEmpty && box.maxWidth < 790)
                        Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Wrap(
                                spacing: 8, runSpacing: 8, children: actions)),
                      const SizedBox(height: 14),
                      Expanded(child: body),
                    ]),
              );
            }),
          ),
        ),
      );
}
