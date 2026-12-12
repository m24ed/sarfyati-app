import 'package:flutter/material.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_repository.dart';
import 'package:get/get.dart';
import '../../../../core/errors/save_error_message.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../actions/savings_detail_actions.dart';
import '../actions/savings_jar_editor.dart';
import '../state/savings_detail_loader.dart';
import '../widgets/savings_detail_body.dart';

class SavingsDetailPage extends StatefulWidget {
  const SavingsDetailPage({super.key, required this.id});
  final String id;
  @override
  State<SavingsDetailPage> createState() => _SavingsDetailPageState();
}

class _SavingsDetailPageState extends State<SavingsDetailPage> {
  final repo = Get.find<SavingsRepository>();
  late final actor = repo.currentUser!.uid;
  late final jarStream = repo.watchSavingsJar(widget.id);
  late final entries = repo.watchSavingsContributions(widget.id);
  late final actions = SavingsDetailActions(repo, actor, action);
  bool busy = false;
  Future<void> action(Future<void> Function() work) async {
    if (!mounted || busy) return;
    setState(() => busy = true);
    try {
      await work();
    } catch (e) {
      if (mounted) showFailure(saveErrorMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('تفاصيل الحصالة')),
      body: StreamBuilder(
          stream: repo.authChanges,
          builder: (context, auth) {
            if (repo.currentUser?.uid != actor) {
              return const Center(
                  child: Text('أعد فتح الحصالة بعد تسجيل الدخول'));
            }
            return SavingsDetailLoader(
                jarStream: jarStream,
                entries: entries,
                actor: actor,
                builder: (data) => SavingsDetailBody(
                    data: data,
                    onEdit: () => showSavingsJarEditor(context, repo, data.jar),
                    onContribute: () => actions.contribute(context, data.jar),
                    onMembers: () => actions.members(context, data.jar),
                    onRevoke: busy
                        ? null
                        : (email) => actions.revoke(data.jar, email),
                    onArchive:
                        busy ? null : () => actions.toggleArchive(data.jar)));
          }));
}
