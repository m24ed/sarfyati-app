import '../planner/planner_page.dart';
import '../../core/models/personal_planner.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/models/personal_note.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';

Future<void> showNoteEditor(BuildContext context, {PersonalNote? note}) async {
  final repo = Get.find<AppRepository>();
  final owner = repo.currentUser?.uid;
  if (owner == null) return;
  await showAppBottomSheet<void>(
      context: context,
      builder: (_) => NoteEditor(
          repository: repo,
          ownerUid: owner,
          id: note?.id ?? repo.newNoteId(owner),
          initial: note));
}

class NotesPage extends StatefulWidget {
  const NotesPage({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final _repo = Get.find<AppRepository>();
  late final String? _owner = _repo.currentUser?.uid;
  late final Stream<List<PersonalNote>> _stream =
      _owner == null ? Stream.value([]) : _repo.watchNotes(_owner);
  String _query = '';
  final Set<String> _busy = {};

  Future<void> _action(PersonalNote note, bool delete) async {
    if (_busy.contains(note.id)) return;
    if (delete &&
        !await confirmAction(
            title: 'حذف الملاحظة؟',
            message: 'سيتم حذف «${note.title}».',
            confirmLabel: 'حذف',
            danger: true)) {
      return;
    }
    if (!mounted || _owner == null) return;
    setState(() => _busy.add(note.id));
    try {
      void syncError(Object error) {
        if (_repo.currentUser?.uid == _owner) {
          showFailure(
              'تعذرت مزامنة الملاحظة. أعد فتح الملاحظات وتحقق من آخر تغيير.');
        }
      }

      final confirmed = delete
          ? await _repo.deleteNote(_owner, note.id, onSyncError: syncError)
          : await _repo.pinNote(_owner, note, onSyncError: syncError);
      if (!confirmed && mounted) showSuccess('التغيير بانتظار المزامنة');
    } catch (error) {
      if (mounted) showFailure(error);
    } finally {
      if (mounted) setState(() => _busy.remove(note.id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: widget.embedded ? null : AppBar(title: const Text('ملاحظاتي')),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showNoteEditor(context),
            icon: const Icon(Icons.edit_note),
            label: const Text('ملاحظة جديدة')),
        body: StreamBuilder(
            stream: _repo.authChanges,
            builder: (context, auth) {
              if (_repo.currentUser?.uid != _owner || _owner == null) {
                return const Center(child: Text('سجّل الدخول لعرض ملاحظاتك'));
              }
              return Column(children: [
                Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Column(children: [
                      Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                  colors: AppColors.financeGradient),
                              borderRadius: BorderRadius.circular(24)),
                          child: const Row(children: [
                            Icon(Icons.notes_rounded,
                                color: AppColors.primaryLight, size: 32),
                            SizedBox(width: 14),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text('فكرة اليوم… بترتيبك',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 19,
                                          fontWeight: FontWeight.w600)),
                                  SizedBox(height: 5),
                                  Text('ملاحظاتك الشخصية، قريبة منك دائمًا',
                                      style: TextStyle(
                                          color: Colors.white70, fontSize: 12)),
                                ]))
                          ])),
                      const SizedBox(height: 16),
                      TextField(
                          onChanged: (value) => setState(() => _query = value),
                          decoration: const InputDecoration(
                              hintText: 'ابحث في ملاحظاتك',
                              prefixIcon: Icon(Icons.search))),
                    ])),
                Expanded(
                    child: StreamBuilder<List<PersonalNote>>(
                        stream: _stream,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return const EmptyState(
                                icon: Icons.cloud_off,
                                title: 'تعذر تحميل الملاحظات',
                                message: 'تحقق من اتصالك ثم أعد فتح الصفحة.');
                          }
                          if (!snapshot.hasData) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }
                          final notes =
                              filterPersonalNotes(snapshot.data!, _query);
                          if (notes.isEmpty) {
                            return EmptyState(
                                icon: Icons.edit_note,
                                title: _query.isEmpty
                                    ? 'مساحة لأفكارك'
                                    : 'لا توجد نتائج',
                                message: _query.isEmpty
                                    ? 'سجّل فكرة أو معلومة تريد الرجوع إليها.'
                                    : 'جرّب كلمة أخرى من العنوان أو النص.');
                          }
                          return ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 0, 20, 100),
                              itemCount: notes.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final note = notes[index];
                                return SoftCard(
                                    onTap: () =>
                                        showNoteEditor(context, note: note),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(children: [
                                            if (note.pinned)
                                              const Padding(
                                                  padding: EdgeInsetsDirectional
                                                      .only(end: 8),
                                                  child: Icon(Icons.push_pin,
                                                      size: 18,
                                                      color: AppColors
                                                          .primaryLight)),
                                            Expanded(
                                                child: Text(note.title,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                        fontSize: 17,
                                                        fontWeight:
                                                            FontWeight.w600))),
                                            PopupMenuButton<String>(
                                                enabled:
                                                    !_busy.contains(note.id),
                                                onSelected: (value) => value ==
                                                        'task'
                                                    ? showPlannerEditor(context,
                                                        kind: PlannerKind.task,
                                                        noteId: note.id,
                                                        title: note.title)
                                                    : _action(note,
                                                        value == 'delete'),
                                                itemBuilder: (_) => [
                                                      const PopupMenuItem(
                                                          value: 'task',
                                                          child: Text(
                                                              'مهمة / تذكير لهذه الملاحظة')),
                                                      PopupMenuItem(
                                                          value: 'pin',
                                                          child: Text(note
                                                                  .pinned
                                                              ? 'إلغاء التثبيت'
                                                              : 'تثبيت بالأعلى')),
                                                      const PopupMenuItem(
                                                          value: 'delete',
                                                          child: Text(
                                                              'حذف الملاحظة')),
                                                    ]),
                                          ]),
                                          if (note.body.isNotEmpty)
                                            Text(note.body,
                                                maxLines: 4,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                                    height: 1.6)),
                                          if (note.pending)
                                            const Padding(
                                                padding:
                                                    EdgeInsets.only(top: 8),
                                                child: Text('بانتظار المزامنة',
                                                    style: TextStyle(
                                                        fontSize: 11,
                                                        color: AppColors
                                                            .primaryLight))),
                                        ]));
                              });
                        })),
              ]);
            }),
      );
}

class NoteEditor extends StatefulWidget {
  const NoteEditor(
      {super.key,
      required this.repository,
      required this.ownerUid,
      required this.id,
      this.initial});
  final AppRepository repository;
  final String ownerUid, id;
  final PersonalNote? initial;
  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _body = TextEditingController(text: widget.initial?.body ?? '');
  late bool _pinned = widget.initial?.pinned ?? false;
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'أضف عنوانًا للملاحظة');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final confirmed = await widget.repository.saveNote(
          ownerUid: widget.ownerUid,
          id: widget.id,
          title: _title.text,
          body: _body.text,
          pinned: _pinned,
          isNew: widget.initial == null,
          onSyncError: (_) {
            if (widget.repository.currentUser?.uid == widget.ownerUid) {
              showFailure(
                  'تعذرت مزامنة الملاحظة. أعد فتح الملاحظات وتحقق من حفظها.');
            }
          });
      if (mounted) {
        Navigator.pop(context);
        showSuccess(confirmed
            ? 'تم حفظ الملاحظة'
            : 'الملاحظة بانتظار المزامنة؛ تحقق من ظهورها بعد الاتصال');
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'تعذر الحفظ. تحقق من الاتصال والصلاحية ثم حاول مجددًا.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !_saving,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.initial == null ? 'ملاحظة جديدة' : 'تعديل الملاحظة',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 18),
              TextField(
                  controller: _title,
                  enabled: !_saving,
                  maxLength: 120,
                  decoration: const InputDecoration(
                      labelText: 'العنوان', hintText: 'شنو تحب تتذكر؟')),
              const SizedBox(height: 8),
              TextField(
                  controller: _body,
                  enabled: !_saving,
                  minLines: 5,
                  maxLines: 10,
                  maxLength: 10000,
                  decoration: const InputDecoration(
                      labelText: 'الملاحظة',
                      alignLabelWithHint: true,
                      hintText: 'اكتب التفاصيل هنا…')),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تثبيت بالأعلى'),
                  secondary: const Icon(Icons.push_pin_outlined),
                  value: _pinned,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _pinned = value)),
              if (_error != null)
                Text(_error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              if (_saving)
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                        'جارٍ الحفظ والمزامنة… يتطلب تأكيد الحفظ اتصالًا بالإنترنت.')),
              const SizedBox(height: 12),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.check),
                      label: Text(_saving ? 'جارٍ الحفظ' : 'حفظ الملاحظة'))),
            ]),
      ));
}
