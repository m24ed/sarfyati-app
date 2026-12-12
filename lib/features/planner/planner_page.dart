import '../../core/errors/save_error_message.dart';
import '../../core/models/personal_note.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/models/personal_planner.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/ui_kit.dart';
import '../../core/services/task_reminders.dart';
import '../../data/app_repository.dart';
import '../notes/notes_page.dart';

String plannerError(Object error) => saveErrorMessage(error);

String plannerTitle(PlannerKind kind) => switch (kind) {
      PlannerKind.goal => 'الأهداف والتوفير',
      PlannerKind.challenge => 'التحديات المالية',
      PlannerKind.task => 'المهام والتذكيرات'
    };
IconData categoryIcon(String category, [String sub = '']) => switch (sub) {
      'هاتف' => Icons.smartphone_rounded,
      'حاسوب' => Icons.laptop_mac_rounded,
      'مطاعم' => Icons.restaurant_rounded,
      'قهوة' => Icons.coffee_rounded,
      'كتب' => Icons.menu_book_rounded,
      'سيارة' => Icons.directions_car_rounded,
      'وقود' => Icons.local_gas_station_rounded,
      'طوارئ' => Icons.health_and_safety_rounded,
      _ => switch (category) {
          'إلكترونيات' => Icons.devices_rounded,
          'المنزل' => Icons.home_rounded,
          'الطعام' => Icons.restaurant_rounded,
          'النقل' => Icons.directions_bus_rounded,
          'التعليم' => Icons.school_rounded,
          'الصحة' => Icons.favorite_rounded,
          'السفر' => Icons.flight_rounded,
          'الادخار' => Icons.account_balance_rounded,
          'شخصي' => Icons.person_rounded,
          _ => Icons.flag_rounded
        }
    };

class PlannerPage extends StatefulWidget {
  const PlannerPage({super.key, required this.kind, this.embedded = false});
  final PlannerKind kind;
  final bool embedded;
  @override
  State<PlannerPage> createState() => _PlannerPageState();
}

class _PlannerPageState extends State<PlannerPage> {
  final repo = Get.find<AppRepository>();
  late final owner = repo.uid;
  late final stream = repo.watchPlanner(owner);
  String query = '';
  String filter = 'الكل';
  final busy = <String>{};

  Future<void> perform(String id, Future<void> Function() action) async {
    if (busy.contains(id)) return;
    setState(() => busy.add(id));
    try {
      await action();
    } catch (e) {
      if (mounted) showFailure(plannerError(e));
    } finally {
      if (mounted) setState(() => busy.remove(id));
    }
  }

  Future<void> edit([PlannerItem? item]) =>
      showPlannerEditor(context, kind: widget.kind, initial: item);
  Future<void> remove(PlannerItem item) async {
    if (await confirmAction(
        title: 'حذف العنصر؟',
        message: 'سيُحذف ${item.title} وسجل تقدمه.',
        confirmLabel: 'حذف',
        danger: true)) {
      await perform(item.id, () => repo.deletePlanner(owner, item.id));
    }
  }

  Future<void> progress(PlannerItem item) async {
    final operationId = repo.plannerRef(owner).doc().id;
    await showAppBottomSheet<void>(
        context: context,
        isDismissible: false,
        builder: (_) => GoalProgressForm(
            item: item,
            onSave: (amount, date) => repo.updatePlannerProgress(
                owner,
                item.id,
                (current) => goalProgressUpdate(current,
                    operationId: operationId, amount: amount, date: date))));
  }

  Future<void> challengeDay(PlannerItem item) async {
    final first = dayOnly(item.date('startsAt')!);
    final end = dayOnly(item.date('endsAt')!);
    final today = dayOnly(DateTime.now());
    if (first.isAfter(today)) {
      showFailure('يبدأ التحدي في ${formatDate(first)}');
      return;
    }
    final last = end.isBefore(today) ? end : today;
    final picked = await showDatePicker(
        context: context,
        initialDate: last,
        firstDate: first,
        lastDate: last,
        helpText: 'اختر يوم الالتزام؛ اختيار يوم مسجل يلغي تسجيله');
    if (picked != null) {
      await perform(
          item.id,
          () => repo.updatePlannerProgress(
              owner,
              item.id,
              (current) => {
                    'days': challengeDaysUpdate(current, picked, DateTime.now(),
                        checked: !item.days.contains(plannerDay(picked)))
                  }));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(title: Text(plannerTitle(widget.kind))),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () => edit(),
          icon: const Icon(Icons.add),
          label: Text(switch (widget.kind) {
            PlannerKind.goal => 'هدف جديد',
            PlannerKind.challenge => 'تحدٍ جديد',
            PlannerKind.task => 'مهمة جديدة'
          })),
      body: StreamBuilder(
          stream: repo.authChanges,
          builder: (context, auth) {
            if (repo.currentUser?.uid != owner) {
              return const Center(
                  child: Text('أعد فتح الصفحة بعد تسجيل الدخول'));
            }
            return StreamBuilder<List<PlannerItem>>(
                stream: stream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const EmptyState(
                        icon: Icons.cloud_off,
                        title: 'تعذر التحميل',
                        message: 'تحقق من الاتصال وأعد فتح الصفحة.');
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final all = snapshot.data!
                      .where((e) => e.kind == widget.kind)
                      .toList();
                  final items = all
                      .where((e) =>
                          '${e.title} ${e.category} ${e.detail}'
                              .contains(query) &&
                          (filter == 'الكل' ||
                              (filter == 'مكتملة'
                                  ? e.completed
                                  : !e.completed)))
                      .toList();
                  return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
                      children: [
                        Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [
                                  Color(0xff273c80),
                                  Color(0xff5362bd)
                                ]),
                                borderRadius: BorderRadius.circular(24)),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                      switch (widget.kind) {
                                        PlannerKind.goal =>
                                          Icons.account_balance_rounded,
                                        PlannerKind.challenge =>
                                          Icons.emoji_events_rounded,
                                        PlannerKind.task =>
                                          Icons.checklist_rounded
                                      },
                                      color: Colors.white,
                                      size: 34),
                                  const SizedBox(height: 10),
                                  Text(plannerTitle(widget.kind),
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 23,
                                          fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 6),
                                  Text(
                                      switch (widget.kind) {
                                        PlannerKind.goal =>
                                          'خطوة صغيرة اليوم تقرّبك من هدفك',
                                        PlannerKind.challenge =>
                                          'عادات أفضل، يومًا بعد يوم',
                                        PlannerKind.task =>
                                          'رتّب يومك واترك التذكير علينا'
                                      },
                                      style: const TextStyle(
                                          color: Colors.white70)),
                                  const SizedBox(height: 12),
                                  Text(
                                      '${all.where((e) => !e.completed).length} جارية  •  ${all.where((e) => e.completed).length} مكتملة',
                                      style:
                                          const TextStyle(color: Colors.white)),
                                ])),
                        const SizedBox(height: 16),
                        TextField(
                            onChanged: (v) => setState(() => query = v.trim()),
                            decoration: const InputDecoration(
                                hintText: 'بحث',
                                prefixIcon: Icon(Icons.search))),
                        const SizedBox(height: 8),
                        Wrap(
                            spacing: 8,
                            children: ['الكل', 'جارية', 'مكتملة']
                                .map((v) => ChoiceChip(
                                    label: Text(v),
                                    selected: filter == v,
                                    onSelected: (_) =>
                                        setState(() => filter = v)))
                                .toList()),
                        if (items.isEmpty)
                          Padding(
                              padding: const EdgeInsets.all(28),
                              child: Text(
                                  all.isEmpty
                                      ? 'ابدأ بإضافة أول ${widget.kind == PlannerKind.goal ? 'هدف' : widget.kind == PlannerKind.challenge ? 'تحدٍ' : 'مهمة'} من الزر أدناه.'
                                      : 'لا توجد نتائج مطابقة',
                                  textAlign: TextAlign.center)),
                        ...items.map((item) => Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: SoftCard(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Row(children: [
                                    Icon(
                                        categoryIcon(
                                            item.category, item.subcategory),
                                        size: 30,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          Text(item.title,
                                              style: const TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.bold)),
                                          Text(
                                              '${item.category} • ${item.subcategory}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall)
                                        ])),
                                    PopupMenuButton<String>(
                                        enabled: !busy.contains(item.id),
                                        onSelected: (v) => v == 'edit'
                                            ? edit(item)
                                            : remove(item),
                                        itemBuilder: (_) => const [
                                              PopupMenuItem(
                                                  value: 'edit',
                                                  child: Text('تعديل')),
                                              PopupMenuItem(
                                                  value: 'delete',
                                                  child: Text('حذف'))
                                            ])
                                  ]),
                                  if (item.detail.isNotEmpty)
                                    Padding(
                                        padding: const EdgeInsets.only(top: 10),
                                        child: Text(item.detail)),
                                  const SizedBox(height: 12),
                                  if (widget.kind == PlannerKind.goal) ...[
                                    Text(goalTypes[item.goalType]!),
                                    const SizedBox(height: 8),
                                    LinearProgressIndicator(
                                        value: item.fraction,
                                        minHeight: 7,
                                        borderRadius: BorderRadius.circular(8)),
                                    const SizedBox(height: 8),
                                    if (item.target > 0)
                                      Text(
                                          '${item.goalType == 'reduce' ? 'الخفض المسجل' : 'التقدم'}: ${formatAmount(item.progress)} / ${formatAmount(item.target)}'),
                                    if (item.date('endsAt') != null)
                                      Text(
                                          'الموعد المستهدف: ${formatDate(item.date('endsAt')!)}'),
                                    if (item.target > 0)
                                      FilledButton.tonalIcon(
                                          onPressed: () => progress(item),
                                          icon: const Icon(Icons.add_chart),
                                          label: const Text(
                                              'تسجيل التقدم / تصحيح')),
                                    if (item.entries.isNotEmpty)
                                      ExpansionTile(
                                          title: Text(
                                              'سجل التقدم (${item.entries.length})'),
                                          tilePadding: EdgeInsets.zero,
                                          children: item.entries.reversed
                                              .map((e) => ListTile(
                                                  title: Text(formatAmount(
                                                      e['amount'] as num)),
                                                  subtitle: Text(formatDate(
                                                      (e['date'] as Timestamp)
                                                          .toDate()))))
                                              .toList()),
                                  ],
                                  if (widget.kind == PlannerKind.challenge) ...[
                                    Text(
                                        '${formatDate(item.date('startsAt')!)} — ${formatDate(item.date('endsAt')!)}'),
                                    const SizedBox(height: 8),
                                    LinearProgressIndicator(
                                        value: item.fraction),
                                    const SizedBox(height: 8),
                                    Text(
                                        '${item.days.length} / ${item.duration} يوم التزام'),
                                    Text(item.completed
                                        ? 'أكملت التحدي 🎉'
                                        : dayOnly(DateTime.now()).isAfter(
                                                dayOnly(item.date('endsAt')!))
                                            ? 'انتهت المدة؛ يمكنك استكمال تسجيل الأيام السابقة'
                                            : 'سجّل اليوم الذي التزمت فيه بالتحدي'),
                                    FilledButton.tonalIcon(
                                        onPressed: busy.contains(item.id)
                                            ? null
                                            : () => challengeDay(item),
                                        icon: const Icon(Icons.event_available),
                                        label:
                                            const Text('تسجيل يوم / التراجع')),
                                    if (item.days.isNotEmpty)
                                      ExpansionTile(
                                          tilePadding: EdgeInsets.zero,
                                          title: const Text('أيام الالتزام'),
                                          children: [
                                            Wrap(
                                                spacing: 6,
                                                children: item.days
                                                    .map((d) =>
                                                        Chip(label: Text(d)))
                                                    .toList())
                                          ]),
                                  ],
                                  if (widget.kind == PlannerKind.task) ...[
                                    if (item.date('endsAt') != null)
                                      Text(
                                          'موعد المهمة: ${formatDate(item.date('endsAt')!)}'),
                                    if (item.date('reminderAt') != null)
                                      Text(
                                          'التذكير: ${formatDate(item.date('reminderAt')!)} • ${TimeOfDay.fromDateTime(item.date('reminderAt')!).format(context)}'),
                                    if (item.noteId.isNotEmpty)
                                      TextButton.icon(
                                          onPressed: () async {
                                            try {
                                              final note = await repo.users
                                                  .doc(owner)
                                                  .collection('notes')
                                                  .doc(item.noteId)
                                                  .get();
                                              if (!context.mounted) return;
                                              if (!note.exists) {
                                                showFailure(
                                                    'الملاحظة المرتبطة محذوفة');
                                                return;
                                              }
                                              await showNoteEditor(context,
                                                  note: PersonalNote.fromDoc(
                                                      note));
                                            } catch (e) {
                                              showFailure(plannerError(e));
                                            }
                                          },
                                          icon: const Icon(Icons.notes),
                                          label: const Text(
                                              'فتح الملاحظة المرتبطة')),
                                  ],
                                  if (widget.kind == PlannerKind.task ||
                                      (widget.kind == PlannerKind.goal &&
                                          item.target == 0))
                                    CheckboxListTile(
                                        contentPadding: EdgeInsets.zero,
                                        value: item.done,
                                        title: Text(item.done
                                            ? 'مكتملة'
                                            : 'وضع علامة إنجاز'),
                                        onChanged: busy.contains(item.id)
                                            ? null
                                            : (v) => perform(
                                                item.id,
                                                () =>
                                                    repo.updatePlannerProgress(
                                                        owner,
                                                        item.id,
                                                        (_) => {'done': v!}))),
                                ])))),
                      ]);
                });
          }));
}

Future<void> showPlannerEditor(BuildContext context,
    {required PlannerKind kind,
    PlannerItem? initial,
    String noteId = '',
    String title = ''}) async {
  final repo = Get.find<AppRepository>();
  final owner = repo.uid;
  final id = initial?.id ?? repo.plannerRef(owner).doc().id;
  await showAppBottomSheet<void>(
      context: context,
      isDismissible: false,
      builder: (_) => PlannerForm(
          kind: kind,
          initial: initial,
          noteId: noteId,
          title: title,
          onSave: (data) =>
              repo.savePlanner(owner, id, data, isNew: initial == null)));
}

class PlannerForm extends StatefulWidget {
  const PlannerForm(
      {super.key,
      required this.kind,
      required this.onSave,
      this.initial,
      this.noteId = '',
      this.title = ''});
  final PlannerKind kind;
  final PlannerItem? initial;
  final String noteId, title;
  final Future<void> Function(Map<String, dynamic>) onSave;
  @override
  State<PlannerForm> createState() => _PlannerFormState();
}

class _PlannerFormState extends State<PlannerForm> {
  late final title =
      TextEditingController(text: widget.initial?.title ?? widget.title);
  late final detail = TextEditingController(text: widget.initial?.detail ?? '');
  late final target = TextEditingController(
      text: widget.initial?.target == null || widget.initial!.target == 0
          ? ''
          : formatEditableAmount(widget.initial!.target));
  late String type = widget.initial?.goalType ?? 'saving',
      category = widget.initial?.category ?? 'شخصي',
      sub = widget.initial?.subcategory ?? 'عادات';
  late DateTime start =
      widget.initial?.date('startsAt') ?? dayOnly(DateTime.now());
  late DateTime? end = widget.initial?.date('endsAt') ??
      (widget.kind == PlannerKind.challenge
          ? dayOnly(DateTime.now()).add(const Duration(days: 6))
          : null);
  late DateTime? reminder = widget.initial?.date('reminderAt');
  bool saving = false;
  String? error;
  @override
  void dispose() {
    title.dispose();
    detail.dispose();
    target.dispose();
    super.dispose();
  }

  Future<void> pickDate(bool first) async {
    final d = await showDatePicker(
        context: context,
        initialDate: first ? start : end ?? DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2120));
    if (d != null && mounted) {
      setState(() {
        if (first) {
          start = d;
        } else {
          end = d;
        }
      });
    }
  }

  Future<void> pickReminder() async {
    final now = DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate:
            reminder != null && reminder!.isAfter(now) ? reminder! : now,
        firstDate: dayOnly(now),
        lastDate: DateTime(2120));
    if (d == null || !mounted) return;
    final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))));
    if (t == null || !mounted) return;
    final value = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    if (!value.isAfter(DateTime.now())) {
      setState(() => error = 'اختر وقتًا قادمًا للتذكير');
      return;
    }
    final allowed = await TaskReminders.requestPermission();
    if (!mounted) return;
    setState(() {
      reminder = value;
      error = allowed
          ? null
          : 'الإشعارات غير مفعلة؛ فعّلها من إعدادات الهاتف لتصلك التذكيرات.';
    });
  }

  Future<void> save() async {
    if (saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (target.text.isNotEmpty && parseAmount(target.text) == null) {
        throw const FormatException('أدخل مبلغًا صالحًا');
      }
      final data = <String, dynamic>{
        'kind': widget.kind.name,
        'title': title.text.trim(),
        'detail': detail.text.trim(),
        'goalType': type,
        'category': category,
        'subcategory': sub,
        'target':
            widget.kind == PlannerKind.goal ? parseAmount(target.text) ?? 0 : 0,
        'startsAt': Timestamp.fromDate(start),
        'endsAt': end == null ? null : Timestamp.fromDate(end!),
        'reminderAt': reminder == null ? null : Timestamp.fromDate(reminder!),
        'noteId': widget.initial?.noteId ?? widget.noteId
      };
      validatePlanner({...data, 'progress': widget.initial?.progress ?? 0});
      await widget.onSave(data);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => error = plannerError(e));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !saving,
      child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: AbsorbPointer(
              absorbing: saving,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                        widget.initial == null
                            ? 'إضافة • ${plannerTitle(widget.kind)}'
                            : 'تعديل ${widget.initial!.title}',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 16),
                    if (widget.kind == PlannerKind.challenge &&
                        widget.initial == null)
                      Wrap(
                          spacing: 6,
                          children: [
                            'أسبوع بدون مطاعم',
                            'أسبوع بدون شراء غير ضروري',
                            'شهر توفير يومي'
                          ]
                              .map((v) => ActionChip(
                                  label: Text(v),
                                  onPressed: () => setState(() {
                                        title.text = v;
                                        category = v.contains('مطاعم')
                                            ? 'الطعام'
                                            : 'الادخار';
                                        sub = v.contains('مطاعم')
                                            ? 'مطاعم'
                                            : 'مستقبل';
                                        end = start.add(Duration(
                                            days:
                                                v.startsWith('شهر') ? 29 : 6));
                                      })))
                              .toList()),
                    TextField(
                        controller: title,
                        maxLength: 120,
                        decoration:
                            const InputDecoration(labelText: 'العنوان')),
                    if (widget.kind == PlannerKind.goal)
                      DropdownButtonFormField<String>(
                          initialValue: type,
                          decoration:
                              const InputDecoration(labelText: 'نوع الهدف'),
                          items: goalTypes.entries
                              .map((e) => DropdownMenuItem(
                                  value: e.key, child: Text(e.value)))
                              .toList(),
                          onChanged: (v) => setState(() => type = v!)),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                        key: ValueKey(category),
                        initialValue: category,
                        decoration: const InputDecoration(labelText: 'التصنيف'),
                        items: plannerCategories.keys
                            .map((c) => DropdownMenuItem(
                                value: c,
                                child: Row(children: [
                                  Icon(categoryIcon(c), size: 20),
                                  const SizedBox(width: 8),
                                  Text(c)
                                ])))
                            .toList(),
                        onChanged: (v) => setState(() {
                              category = v!;
                              sub = plannerCategories[category]!.first;
                            })),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                        key: ValueKey('$category/$sub'),
                        initialValue: sub,
                        decoration: const InputDecoration(labelText: 'التفرع'),
                        items: plannerCategories[category]!
                            .map((c) => DropdownMenuItem(
                                value: c,
                                child: Row(children: [
                                  Icon(categoryIcon(category, c), size: 20),
                                  const SizedBox(width: 8),
                                  Text(c)
                                ])))
                            .toList(),
                        onChanged: (v) => setState(() => sub = v!)),
                    if (widget.kind == PlannerKind.goal) ...[
                      const SizedBox(height: 12),
                      TextField(
                          controller: target,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: const [
                            ThousandsSeparatorInputFormatter()
                          ],
                          decoration: InputDecoration(
                              labelText: type == 'reduce'
                                  ? 'مبلغ الخفض المستهدف (اختياري)'
                                  : 'المبلغ المستهدف (اختياري)')),
                      const Text(
                          'بدون مبلغ، يتابع الهدف بالإنجاز. مبالغ التوفير هنا لا تُخصم من المحفظة.')
                    ],
                    if (widget.kind == PlannerKind.challenge)
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('بداية التحدي'),
                          subtitle: Text(formatDate(start)),
                          onTap: () => pickDate(true)),
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(widget.kind == PlannerKind.challenge
                            ? 'نهاية التحدي'
                            : 'موعد مستهدف (اختياري)'),
                        subtitle:
                            Text(end == null ? 'غير محدد' : formatDate(end!)),
                        onTap: () => pickDate(false),
                        trailing:
                            widget.kind != PlannerKind.challenge && end != null
                                ? IconButton(
                                    onPressed: () => setState(() => end = null),
                                    icon: const Icon(Icons.close))
                                : const Icon(Icons.calendar_month)),
                    if (widget.kind == PlannerKind.task) ...[
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('تذكير على الهاتف'),
                          subtitle: Text(reminder == null
                              ? 'بدون تذكير'
                              : '${formatDate(reminder!)} • ${TimeOfDay.fromDateTime(reminder!).format(context)}'),
                          onTap: pickReminder,
                          trailing: reminder == null
                              ? const Icon(Icons.notifications_outlined)
                              : IconButton(
                                  onPressed: () =>
                                      setState(() => reminder = null),
                                  icon: const Icon(Icons.close))),
                      const Text(
                          'قد يتأخر التنبيه حسب توفير البطارية. يتوقف عند إنجاز المهمة أو حذفها.')
                    ],
                    TextField(
                        controller: detail,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 4000,
                        decoration: const InputDecoration(
                            labelText: 'التفاصيل (اختياري)')),
                    if (error != null)
                      Text(error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    const SizedBox(height: 12),
                    FilledButton(
                        onPressed: save,
                        child: Text(saving ? 'جارٍ الحفظ…' : 'حفظ')),
                    OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('إلغاء')),
                  ]))));
}

class GoalProgressForm extends StatefulWidget {
  const GoalProgressForm({super.key, required this.item, required this.onSave});
  final PlannerItem item;
  final Future<void> Function(double, DateTime) onSave;
  @override
  State<GoalProgressForm> createState() => _GoalProgressFormState();
}

class _GoalProgressFormState extends State<GoalProgressForm> {
  final amount = TextEditingController();
  bool subtract = false, saving = false;
  String? error;
  DateTime date = dayOnly(DateTime.now());
  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final value = parseAmount(amount.text);
      if (value == null || value <= 0) {
        throw const FormatException('أدخل مبلغًا موجبًا');
      }
      await widget.onSave(subtract ? -value : value, date);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = plannerError(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !saving,
      child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: AbsorbPointer(
              absorbing: saving,
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('تقدم ${widget.item.title}',
                        style: Theme.of(context).textTheme.titleLarge),
                    Text(
                        'المسجل: ${formatAmount(widget.item.progress)} • المتبقي: ${formatAmount(widget.item.target - widget.item.progress)}'),
                    SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('سحب / تصحيح بالنقص'),
                        value: subtract,
                        onChanged: (v) => setState(() => subtract = v)),
                    TextField(
                        controller: amount,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: const [
                          ThousandsSeparatorInputFormatter()
                        ],
                        decoration: const InputDecoration(labelText: 'المبلغ')),
                    ListTile(
                        title: const Text('التاريخ'),
                        subtitle: Text(formatDate(date)),
                        onTap: () async {
                          final d = await showDatePicker(
                              context: context,
                              initialDate: date,
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now());
                          if (d != null && mounted) setState(() => date = d);
                        }),
                    if (error != null)
                      Text(error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    FilledButton(
                        onPressed: save,
                        child: Text(saving ? 'جارٍ الحفظ…' : 'حفظ التقدم')),
                    OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('إلغاء')),
                  ]))));
}
