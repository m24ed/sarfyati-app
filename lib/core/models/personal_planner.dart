import 'package:cloud_firestore/cloud_firestore.dart';

enum PlannerKind { goal, challenge, task }

const goalTypes = {
  'purchase': 'شراء',
  'saving': 'توفير',
  'reduce': 'تقليل المصروف',
  'personal': 'هدف فردي',
  'other': 'أخرى'
};
const plannerCategories = <String, List<String>>{
  'إلكترونيات': ['هاتف', 'حاسوب', 'أجهزة منزلية', 'أخرى'],
  'المنزل': ['أثاث', 'صيانة', 'إيجار', 'أخرى'],
  'الطعام': ['مطاعم', 'مشتريات البيت', 'قهوة', 'أخرى'],
  'النقل': ['سيارة', 'وقود', 'مواصلات', 'أخرى'],
  'التعليم': ['دراسة', 'دورات', 'كتب', 'أخرى'],
  'الصحة': ['علاج', 'رياضة', 'أخرى'],
  'السفر': ['رحلة', 'إجازة', 'أخرى'],
  'الادخار': ['طوارئ', 'مستقبل', 'أخرى'],
  'شخصي': ['عادات', 'عائلة', 'هدايا', 'أخرى'],
  'أخرى': ['أخرى'],
};

String plannerDay(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
DateTime dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);
int calendarDays(DateTime start, DateTime end) =>
    DateTime.utc(end.year, end.month, end.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays +
    1;

class PlannerItem {
  const PlannerItem(this.id, this.data);
  final String id;
  final Map<String, dynamic> data;
  String get title => data['title'] as String;
  String get detail => data['detail'] as String? ?? '';
  PlannerKind get kind => PlannerKind.values.byName(data['kind'] as String);
  String get goalType => data['goalType'] as String? ?? 'saving';
  String get category => data['category'] as String? ?? 'أخرى';
  String get subcategory => data['subcategory'] as String? ?? 'أخرى';
  double get target => (data['target'] as num? ?? 0).toDouble();
  double get progress => (data['progress'] as num? ?? 0).toDouble();
  bool get done => data['done'] == true;
  String get noteId => data['noteId'] as String? ?? '';
  DateTime? date(String key) => (data[key] as Timestamp?)?.toDate();
  List<Map<String, dynamic>> get entries => (data['entries'] as List? ?? [])
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();
  List<String> get days => List<String>.from(data['days'] as List? ?? []);
  int get duration => kind == PlannerKind.challenge
      ? calendarDays(date('startsAt')!, date('endsAt')!)
      : 0;
  bool get completed => kind == PlannerKind.challenge
      ? days.length >= duration
      : target > 0 && kind == PlannerKind.goal
          ? progress >= target
          : done;
  double get fraction => kind == PlannerKind.challenge
      ? (days.length / duration).clamp(0, 1)
      : target > 0
          ? (progress / target).clamp(0, 1)
          : done
              ? 1
              : 0;
}

void validatePlanner(Map<String, dynamic> data) {
  final item = PlannerItem('', data);
  if (item.title.trim().isEmpty ||
      item.title.length > 120 ||
      item.detail.length > 4000) {
    throw const FormatException(
        'أدخل عنوانًا حتى 120 حرفًا وتفاصيل حتى 4000 حرف');
  }
  if (!plannerCategories.containsKey(item.category) ||
      !plannerCategories[item.category]!.contains(item.subcategory)) {
    throw const FormatException('اختر التصنيف والتفرع');
  }
  if (!item.target.isFinite ||
      item.target < 0 ||
      item.target > 1000000000000 ||
      !item.progress.isFinite ||
      item.progress < 0 ||
      (item.target > 0 && item.progress > item.target)) {
    throw const FormatException('المبلغ المستهدف لا يقل عن التقدم المسجل');
  }
  if (!goalTypes.containsKey(item.goalType)) {
    throw const FormatException('نوع الهدف غير صالح');
  }
  if (item.kind == PlannerKind.challenge &&
      (item.date('startsAt') == null ||
          item.date('endsAt') == null ||
          item.duration < 1 ||
          item.duration > 366)) {
    throw const FormatException('مدة التحدي من يوم إلى 366 يومًا');
  }
}

Map<String, dynamic> goalProgressUpdate(PlannerItem item,
    {required String operationId,
    required double amount,
    required DateTime date}) {
  if (item.kind != PlannerKind.goal || item.target <= 0) {
    throw const FormatException('هذا الهدف لا يتتبع مبلغًا');
  }
  if (!amount.isFinite || amount == 0 || amount.abs() < 0.01) {
    throw const FormatException('أدخل مبلغًا صالحًا لا يقل عن 0.01');
  }
  for (final entry in item.entries) {
    if (entry['id'] == operationId) {
      if (entry['amount'] != amount ||
          (entry['date'] as Timestamp).toDate() != date) {
        throw const FormatException(
            'سُجلت هذه العملية سابقًا؛ أعد فتح سجل التقدم');
      }
      return {};
    }
  }
  final next = ((item.progress + amount) * 100).round() / 100;
  if (!amount.isFinite || amount == 0 || next < 0 || next > item.target) {
    throw const FormatException(
        'المبلغ يجب أن يكون ضمن المتبقي أو المدخر الحالي');
  }
  if (item.entries.length >= 1000) {
    throw const FormatException('وصل سجل التقدم إلى الحد الأقصى');
  }
  return {
    'progress': next,
    'done': next >= item.target,
    'entries': [
      ...item.entries,
      {'id': operationId, 'amount': amount, 'date': Timestamp.fromDate(date)}
    ]
  };
}

List<String> challengeDaysUpdate(PlannerItem item, DateTime date, DateTime now,
    {bool? checked}) {
  if (item.kind != PlannerKind.challenge ||
      dayOnly(date).isAfter(dayOnly(now)) ||
      dayOnly(date).isBefore(dayOnly(item.date('startsAt')!)) ||
      dayOnly(date).isAfter(dayOnly(item.date('endsAt')!))) {
    throw const FormatException('اختر يومًا ضمن مدة التحدي وليس في المستقبل');
  }
  final key = plannerDay(date);
  final days = [...item.days];
  if (checked == false || (checked == null && days.contains(key))) {
    days.remove(key);
  } else if (!days.contains(key)) {
    days.add(key);
  }
  return days..sort();
}
