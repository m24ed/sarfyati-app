import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import '../../core/models/financial_commitment_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/ui_kit.dart';

import '../../core/widgets/desktop_detail_workspace.dart';
import '../../core/widgets/desktop_glass.dart';

part 'desktop_commitment_card.dart';

const durationOptions = <int>[6, 12, 18, 24, 36, 48, 60];
const intervalOptions = <int>[1, 2, 3, 6, 12];
String monthsLabel(int v) => v == 12
    ? 'سنة واحدة'
    : v == 24
        ? 'سنتان'
        : v % 12 == 0
            ? '${v ~/ 12} سنوات'
            : '$v شهرًا';

class CommitmentSummary extends StatelessWidget {
  const CommitmentSummary(
      {super.key,
      required this.firstLabel,
      required this.firstValue,
      required this.secondLabel,
      required this.secondValue,
      required this.icon});
  final String firstLabel, secondLabel;
  final double firstValue, secondValue;
  final IconData icon;
  @override
  Widget build(BuildContext context) => SoftCard(
      color: AppColors.primary.withValues(alpha: .08),
      child: Column(children: [
        IconBadge(icon, size: 54),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: SummaryValue(firstLabel, firstValue)),
          Container(width: 1, height: 44, color: Colors.black12),
          Expanded(child: SummaryValue(secondLabel, secondValue))
        ])
      ]));
}

class SummaryValue extends StatelessWidget {
  const SummaryValue(this.label, this.value, {super.key});
  final String label;
  final double value;
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(label, textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text(formatAmount(value),
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: AppColors.primary, fontWeight: FontWeight.w800))
      ]);
}

class CommitmentCard extends StatelessWidget {
  const CommitmentCard(
      {super.key,
      required this.title,
      required this.subtitle,
      required this.icon,
      required this.remaining,
      this.paidAmount = 0,
      this.payments = const [],
      required this.payment,
      required this.paidCount,
      required this.totalCount,
      required this.nextDueDate,
      required this.notes,
      required this.onPay,
      required this.onUndo,
      required this.onEdit,
      required this.onDelete});
  final String title, subtitle, notes;
  final IconData icon;
  final double remaining, payment, paidAmount;
  final List<CommitmentPayment> payments;
  final int paidCount, totalCount;
  final DateTime? nextDueDate;
  final VoidCallback? onPay, onUndo;
  final VoidCallback onEdit, onDelete;
  @override
  Widget build(BuildContext context) => isDesktopDashboard
      ? DesktopCommitmentCard(this)
      : SoftCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconBadge(icon),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  Text(subtitle,
                      style: const TextStyle(color: AppColors.primary))
                ])),
            PopupMenuButton<String>(
                icon: const Icon(SolarIconsOutline.menuDots),
                onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('تعديل')),
                      PopupMenuItem(value: 'delete', child: Text('حذف'))
                    ])
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text('المتبقي: ${formatAmount(remaining)}')),
            Flexible(
                child: Text('عمليات تسديد مسجلة: ${payments.length}',
                    textAlign: TextAlign.end))
          ]),
          const SizedBox(height: 8),
          LinearProgressIndicator(
              value: paidAmount + remaining <= 0
                  ? 0
                  : (paidAmount / (paidAmount + remaining)).clamp(0, 1),
              minHeight: 8,
              borderRadius: BorderRadius.circular(99)),
          const SizedBox(height: 8),
          Text('المسدد: ${formatAmount(paidAmount)}'),
          if (remaining <= 0.000001) const Text('اكتمل التسديد'),
          ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('الجدول التقديري'),
              children: [
                Text(
                    'توزيع تقديري: $totalCount دفعة، قيمة الواحدة ${formatAmount(payment)}'),
                const Text(
                    'يمكنك تسديد أي مبلغ ضمن المتبقي. كل تسجيل يُحسب عملية تسديد واحدة.'),
                if (nextDueDate != null)
                  Text(
                      'الموعد التقديري حسب الخطة: ${formatDate(nextDueDate!)}'),
              ]),
          if (notes.isNotEmpty) ...[const SizedBox(height: 8), Text(notes)],
          if (payments.isNotEmpty)
            ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('سجل التسديدات (${payments.length})'),
                children: payments.reversed
                    .map((p) => ListTile(
                        title: Text(formatAmount(p.amount)),
                        subtitle: Text(formatDate(p.date)),
                        leading: const Icon(Icons.receipt_long)))
                    .toList()),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: FilledButton.icon(
                    onPressed: onPay,
                    icon: Icon(onPay == null
                        ? SolarIconsOutline.checkCircle
                        : SolarIconsOutline.banknote),
                    label: Text(onPay == null ? 'مكتمل' : 'تسجيل دفعة'))),
            if (onUndo != null) ...[
              const SizedBox(width: 8),
              IconButton.outlined(
                  tooltip: 'التراجع عن آخر دفعة',
                  onPressed: onUndo,
                  icon: const Icon(SolarIconsOutline.undoLeft))
            ]
          ])
        ]));
}

class DebtDraft {
  const DebtDraft(
      {required this.partyName,
      required this.amount,
      required this.direction,
      required this.startDate,
      required this.durationMonths,
      required this.intervalMonths,
      required this.notes});
  final String partyName, notes;
  final double amount;
  final DebtDirection direction;
  final DateTime startDate;
  final int durationMonths, intervalMonths;
}

class DebtForm extends StatefulWidget {
  const DebtForm({super.key, this.initial, this.isAdvance = false});
  final DebtRecord? initial;
  final bool isAdvance;
  @override
  State<DebtForm> createState() => DebtFormState();
}

class DebtFormState extends State<DebtForm> {
  final key = GlobalKey<FormState>();
  late final TextEditingController party, amount, notes;
  late DebtDirection direction;
  late DateTime date;
  late int duration, interval;
  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    party = TextEditingController(text: d?.partyName ?? '');
    amount = TextEditingController(
        text: d == null ? '' : formatEditableAmount(d.amount));
    notes = TextEditingController(text: d?.notes ?? '');
    direction = d?.direction ?? DebtDirection.owedToMe;
    date = d?.startDate ?? DateTime.now();
    duration = d?.durationMonths ?? 12;
    interval = d?.intervalMonths ?? 1;
  }

  @override
  void dispose() {
    party.dispose();
    amount.dispose();
    notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormSheet(
          title: widget.initial == null
              ? (widget.isAdvance ? 'سلفة جديدة' : 'دين جديد')
              : (widget.isAdvance ? 'تعديل السلفة' : 'تعديل الدين'),
          formKey: key,
          children: [
            SegmentedButton<DebtDirection>(segments: [
              ButtonSegment(
                  value: DebtDirection.owedToMe,
                  label: Text(widget.isAdvance ? 'أعطيتها' : 'لي عنده'),
                  icon: Icon(SolarIconsOutline.arrowLeftDown)),
              ButtonSegment(
                  value: DebtDirection.iOwe,
                  label: Text(widget.isAdvance ? 'استلمتها' : 'عليّ له'),
                  icon: Icon(SolarIconsOutline.arrowRightUp))
            ], selected: {
              direction
            }, onSelectionChanged: (v) => setState(() => direction = v.first)),
            TextFormField(
                controller: party,
                decoration: const InputDecoration(labelText: 'اسم الشخص'),
                validator: requiredText),
            AmountField(
                controller: amount,
                label: widget.isAdvance ? 'مبلغ السلفة' : 'مبلغ الدين'),
            ScheduleFields(
                startDate: date,
                duration: duration,
                interval: interval,
                onDate: (v) => setState(() => date = v),
                onDuration: (v) => setState(() {
                      duration = v;
                      if (interval > v) interval = 1;
                    }),
                onInterval: (v) => setState(() => interval = v)),
            TextFormField(
                controller: notes,
                maxLines: 2,
                decoration:
                    const InputDecoration(labelText: 'ملاحظات (اختياري)')),
            AppBottomActionButton(
                label: widget.initial == null
                    ? (widget.isAdvance ? 'حفظ السلفة' : 'حفظ الدين')
                    : 'حفظ التعديل',
                icon: SolarIconsOutline.diskette,
                onPressed: submit)
          ]);
  void submit() {
    if (!key.currentState!.validate()) return;
    Navigator.of(context).pop(DebtDraft(
        partyName: party.text.trim(),
        amount: parseAmount(amount.text)!,
        direction: direction,
        startDate: date,
        durationMonths: duration,
        intervalMonths: interval,
        notes: notes.text.trim()));
  }
}

class InstallmentDraft {
  const InstallmentDraft(
      {required this.itemName,
      required this.merchantName,
      required this.totalAmount,
      required this.downPayment,
      required this.startDate,
      required this.durationMonths,
      required this.intervalMonths,
      required this.notes});
  final String itemName, merchantName, notes;
  final double totalAmount, downPayment;
  final DateTime startDate;
  final int durationMonths, intervalMonths;
}

class InstallmentForm extends StatefulWidget {
  const InstallmentForm({super.key, this.initial});
  final InstallmentPlanRecord? initial;
  @override
  State<InstallmentForm> createState() => InstallmentFormState();
}

class InstallmentFormState extends State<InstallmentForm> {
  final key = GlobalKey<FormState>();
  late final TextEditingController item, merchant, total, down, notes;
  late DateTime date;
  late int duration, interval;
  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    item = TextEditingController(text: p?.itemName ?? '');
    merchant = TextEditingController(text: p?.merchantName ?? '');
    total = TextEditingController(
        text: p == null ? '' : formatEditableAmount(p.totalAmount));
    down = TextEditingController(
        text: p == null || p.downPayment == 0
            ? ''
            : formatEditableAmount(p.downPayment));
    notes = TextEditingController(text: p?.notes ?? '');
    date = p?.startDate ?? DateTime.now();
    duration = p?.durationMonths ?? 12;
    interval = p?.intervalMonths ?? 1;
    total.addListener(refresh);
    down.addListener(refresh);
  }

  @override
  void dispose() {
    total.removeListener(refresh);
    down.removeListener(refresh);
    item.dispose();
    merchant.dispose();
    total.dispose();
    down.dispose();
    notes.dispose();
    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final price = parseAmount(total.text) ?? 0;
    final first = parseAmount(down.text) ?? 0;
    final count = (duration / interval).ceil();
    final payment = count == 0 ? 0 : (price - first).clamp(0, price) / count;
    return FormSheet(
        title: widget.initial == null ? 'تقسيط جديد' : 'تعديل التقسيط',
        formKey: key,
        children: [
          TextFormField(
              controller: item,
              decoration: const InputDecoration(labelText: 'ماذا اشتريت؟'),
              validator: requiredText),
          TextFormField(
              controller: merchant,
              decoration:
                  const InputDecoration(labelText: 'اسم البائع (اختياري)')),
          AmountField(controller: total, label: 'السعر الكلي'),
          TextFormField(
              controller: down,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [ThousandsSeparatorInputFormatter()],
              decoration:
                  const InputDecoration(labelText: 'الدفعة الأولى (اختياري)'),
              validator: (v) {
                final x = parseAmount(v ?? '') ?? 0;
                final price = parseAmount(total.text) ?? 0;
                return x < 0 || (price > 0 && x >= price)
                    ? 'يجب أن تكون أقل من السعر الكلي'
                    : null;
              }),
          ScheduleFields(
              startDate: date,
              duration: duration,
              interval: interval,
              onDate: (v) => setState(() => date = v),
              onDuration: (v) => setState(() {
                    duration = v;
                    if (interval > v) interval = 1;
                  }),
              onInterval: (v) => setState(() => interval = v)),
          SoftCard(
              color: AppColors.primary.withValues(alpha: .07),
              padding: const EdgeInsets.all(13),
              child: Row(children: [
                const Icon(SolarIconsOutline.calculator,
                    color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(
                        'تقدير فقط: $count دفعة × ${formatAmount(payment)}\nأنت تحدد مبلغ كل تسديد عند دفعه.',
                        style: const TextStyle(fontWeight: FontWeight.w800)))
              ])),
          TextFormField(
              controller: notes,
              maxLines: 2,
              decoration:
                  const InputDecoration(labelText: 'ملاحظات (اختياري)')),
          AppBottomActionButton(
              label: widget.initial == null ? 'حفظ التقسيط' : 'حفظ التعديل',
              icon: SolarIconsOutline.diskette,
              onPressed: submit)
        ]);
  }

  void submit() {
    if (!key.currentState!.validate()) return;
    Navigator.of(context).pop(InstallmentDraft(
        itemName: item.text.trim(),
        merchantName: merchant.text.trim(),
        totalAmount: parseAmount(total.text)!,
        downPayment: parseAmount(down.text) ?? 0,
        startDate: date,
        durationMonths: duration,
        intervalMonths: interval,
        notes: notes.text.trim()));
  }
}

String? requiredText(String? v) =>
    v == null || v.trim().isEmpty ? 'هذا الحقل مطلوب' : null;

class AmountField extends StatelessWidget {
  const AmountField({super.key, required this.controller, required this.label});
  final TextEditingController controller;
  final String label;
  @override
  Widget build(BuildContext context) => TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: const [ThousandsSeparatorInputFormatter()],
      decoration: InputDecoration(labelText: label),
      validator: (v) =>
          (parseAmount(v ?? '') ?? 0) <= 0 ? 'أدخل مبلغًا صحيحًا' : null);
}

class FormSheet extends StatelessWidget {
  const FormSheet(
      {super.key,
      required this.title,
      required this.formKey,
      required this.children});
  final String title;
  final GlobalKey<FormState> formKey;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
      key: const ValueKey('commitment-form-padding'),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      child: Form(
          key: formKey,
          child: SingleChildScrollView(
              key: const ValueKey('commitment-form-scroll'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 16),
                    for (final child in children) ...[
                      child,
                      const SizedBox(height: 12)
                    ]
                  ]))));
}

class ScheduleFields extends StatelessWidget {
  const ScheduleFields(
      {super.key,
      required this.startDate,
      required this.duration,
      required this.interval,
      required this.onDate,
      required this.onDuration,
      required this.onInterval});
  final DateTime startDate;
  final int duration, interval;
  final ValueChanged<DateTime> onDate;
  final ValueChanged<int> onDuration, onInterval;
  @override
  Widget build(BuildContext context) => Column(children: [
        const Text('جدول تقديري للتخطيط؛ لا يفرض مبلغ التسديد الفعلي.'),
        ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(SolarIconsOutline.calendar),
            title: const Text('تاريخ أول استحقاق'),
            subtitle: Text(formatDate(startDate)),
            trailing: const Icon(SolarIconsOutline.calendarMark),
            onTap: () async {
              final x = await showDatePicker(
                  context: context,
                  initialDate: startDate,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2120));
              if (x != null) onDate(x);
            }),
        Row(children: [
          Expanded(
              child: DropdownButtonFormField<int>(
                  icon: const Icon(SolarIconsOutline.altArrowDown),
                  initialValue: duration,
                  decoration: const InputDecoration(labelText: 'المدة الكلية'),
                  items: durationOptions
                      .map((v) => DropdownMenuItem(
                          value: v, child: Text(monthsLabel(v))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) onDuration(v);
                  })),
          const SizedBox(width: 10),
          Expanded(
              child: DropdownButtonFormField<int>(
                  icon: const Icon(SolarIconsOutline.altArrowDown),
                  key: ValueKey('$duration-$interval'),
                  initialValue: interval,
                  decoration: const InputDecoration(labelText: 'تكرار الدفع'),
                  items: intervalOptions
                      .where((v) => v <= duration)
                      .map((v) => DropdownMenuItem(
                          value: v,
                          child: Text(v == 1 ? 'كل شهر' : 'كل $v أشهر')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) onInterval(v);
                  }))
        ])
      ]);
}
