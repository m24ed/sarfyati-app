import 'package:flutter/material.dart';
import '../../core/models/personal_planner.dart';
import '../../core/widgets/desktop_detail_workspace.dart';
import '../planner/planner_page.dart';
import 'notes_page.dart';

class NotesHub extends StatelessWidget {
  const NotesHub({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
      length: 2,
      child: isDesktopDashboard
          ? const DesktopDetailWorkspace(
              title: 'الملاحظات والمهام',
              section: 'التخطيط والتقارير',
              labels: ['ملاحظاتي', 'المهام والتذكيرات'],
              pages: [
                NotesPage(embedded: true),
                PlannerPage(kind: PlannerKind.task, embedded: true),
              ],
            )
          : Scaffold(
              appBar: AppBar(
                  title: const Text('الملاحظات والمهام'),
                  bottom: const TabBar(tabs: [
                    Tab(icon: Icon(Icons.notes), text: 'ملاحظاتي'),
                    Tab(icon: Icon(Icons.checklist), text: 'المهام والتذكيرات')
                  ])),
              body: const TabBarView(children: [
                NotesPage(embedded: true),
                PlannerPage(kind: PlannerKind.task, embedded: true)
              ]),
            ));
}
