# 📱 تطبيق الصرفيات — Flutter + BLoC

تطبيق موبايل احترافي لإدارة المصاريف والسلف بمعمارية BLoC كاملة.

---

## 🚀 خطوات التشغيل

```bash
# 1. أنشئ مشروع Flutter جديد
flutter create sarfiyat_app
cd sarfiyat_app

# 2. استبدل lib/ و pubspec.yaml بملفات هذا المشروع

# 3. ثبّت المكتبات
flutter pub get

# 4. شغّل
flutter run
```

---

## 🗂️ هيكل المشروع

```
lib/
├── core/
│   ├── constants/
│   │   └── app_constants.dart        # ثوابت وأسماء الجداول والـ routes
│   ├── services/
│   │   └── pdf_service.dart          # محرك PDF الاحترافي
│   ├── theme/
│   │   └── app_theme.dart            # الألوان والخطوط والتصميم
│   ├── utils/
│   │   ├── app_utils.dart            # تنسيق الأرقام والتواريخ
│   │   ├── database_helper.dart      # SQLite singleton
│   │   └── service_locator.dart      # GetIt DI
│   └── widgets/
│       ├── main_scaffold.dart        # Bottom Navigation (5 tabs)
│       └── shared_widgets.dart       # StatCard, EmptyState, TreasuryCard...
│
├── features/
│   ├── accounts/                     # الحسابات والقوائم
│   │   ├── data/models/              # AccountModel, ExpenseListModel, SubListModel
│   │   ├── data/repositories/        # AccountRepository
│   │   └── presentation/
│   │       ├── bloc/accounts_bloc.dart
│   │       └── pages/
│   │           ├── accounts_page.dart
│   │           ├── account_detail_page.dart
│   │           ├── list_detail_page.dart
│   │           └── sub_list_detail_page.dart  ✅ مُصلَح
│   │
│   ├── advance/                      # BLoC مخصص للسلف per-client
│   │   └── presentation/bloc/advance_bloc.dart  ✅ جديد
│   │
│   ├── clients/                      # إدارة العملاء
│   │   ├── data/models/client_model.dart
│   │   ├── data/repositories/client_repository.dart
│   │   └── presentation/
│   │       ├── bloc/clients_bloc.dart
│   │       └── pages/
│   │           ├── clients_page.dart
│   │           └── client_detail_page.dart  ✅ مكتمل
│   │
│   ├── expenses/                     # المصاريف والسلف العامة
│   │   ├── data/models/expense_model.dart   # ExpenseModel + AdvanceModel
│   │   ├── data/repositories/expense_repository.dart
│   │   └── presentation/bloc/expenses_bloc.dart
│   │
│   ├── dashboard/                    # لوحة التحكم
│   │   └── presentation/
│   │       ├── bloc/dashboard_bloc.dart
│   │       └── pages/dashboard_page.dart
│   │
│   ├── summary/                      # خلاصة الصرفيات
│   │   └── presentation/pages/summary_page.dart
│   │
│   └── reports/                      # التقارير والـ PDF
│       └── presentation/pages/
│           ├── reports_page.dart     ✅ جديد (رسوم بيانية)
│           └── pdf_preview_page.dart ✅ جديد
│
└── main.dart                         # Entry point + routing كامل
```

---

## 📦 المكتبات

| المكتبة | الاستخدام |
|--------|-----------|
| `flutter_bloc` + `bloc` | State Management |
| `equatable` | مقارنة States |
| `sqflite` | قاعدة بيانات محلية |
| `get_it` | Dependency Injection |
| `google_fonts` | خط Cairo |
| `fl_chart` | رسوم بيانية (Bar + Pie) |
| `pdf` + `printing` | تصدير PDF + مشاركة |
| `intl` | تنسيق الأرقام والتواريخ بالعربي |

---

## 🎯 معمارية BLoC

```
UI → Event → BLoC → Repository → DB
              ↓
           State → UI
```

**مثال كامل - إضافة مصروف:**
```dart
// 1. UI ترسل Event
context.read<ExpensesBloc>().add(AddExpense(
  itemName: 'سمنت',
  unitPrice: 25000,
  quantity: 10,
  expenseType: AppConstants.fromAdvance,
  subListId: subListId,
  clientId: clientId,
  expenseDate: DateTime.now(),
));

// 2. BLoC يعالج ويستدعي Repository
await _repository.addExpense(...);
emit(ExpensesActionSuccess('تمت الإضافة'));
add(LoadExpensesBySubList(subListId)); // يُعيد التحميل

// 3. UI تستجيب
BlocConsumer<ExpensesBloc, ExpensesState>(
  listener: (ctx, state) {
    if (state is ExpensesActionSuccess) showSnackBar(...);
  },
  builder: (ctx, state) {
    if (state is ExpensesLoaded) return _buildList(state.expenses);
    ...
  },
)
```

---

## 🗄️ قاعدة البيانات (SQLite)

6 جداول متصلة:

```
accounts
   └── expense_lists
           └── sub_lists
                   └── expenses  (+ expense_type: سلفة/شخصي)
   └── advances  (per client per account)
clients  (مربوط بـ accounts اختياري)
```

---

## ✅ الميزات المكتملة

### لوحة التحكم
- [x] الصندوق (حسابي تلقائي)
- [x] آخر المصاريف والسلف
- [x] عدد الحسابات والعملاء

### الحسابات
- [x] إنشاء / تعديل / حذف حساب
- [x] قوائم داخل الحساب
- [x] قوائم فرعية لكل عميل
- [x] تبويب السلف داخل الحساب
- [x] تبويب العملاء داخل الحساب

### المصاريف
- [x] إضافة مصروف (اسم - سعر مفرد - عدد)
- [x] حساب السعر الكلي تلقائياً
- [x] نوع: من السلفة / من حسابه الشخصي
- [x] Swipe to Delete مع تأكيد
- [x] تاريخ قابل للتعديل

### السلف
- [x] إضافة سلفة لأي عميل على أي حساب
- [x] عرض السلف per-client و per-account
- [x] الصندوق = السلف - المصاريف
- [x] Swipe to Delete

### العملاء
- [x] إضافة / تعديل / حذف
- [x] صلاحية مدير
- [x] إجمالي مصاريفه
- [x] إجمالي سلفه
- [x] رصيد متبقٍ
- [x] دائن / مدين بالألوان
- [x] تاريخ المصاريف الكامل
- [x] تاريخ السلف الكامل مع إضافة سلفة من داخل صفحة العميل

### خلاصة الصرفيات
- [x] فلتر بالحساب
- [x] فلتر بالعميل
- [x] ملخص كل حساب
- [x] ملخص كل عميل (دائن/مدين)

### التقارير 📊
- [x] نظرة عامة + Pie Chart (سلف/مصاريف/صندوق)
- [x] Bar Chart مقارنة الحسابات
- [x] أعلى العملاء مصاريف
- [x] قائمة الدائنين
- [x] قائمة المدينين
- [x] ترتيب العملاء حسب المصاريف

### تصدير PDF 📄
- [x] PDF لكل قائمة مصاريف (جداول احترافية)
- [x] PDF ملخص الحساب كاملاً
- [x] Header باللون الداكن مع اسم الحساب
- [x] بطاقة الصندوق (أخضر/أحمر)
- [x] جداول per-sublist بألوان متناوبة
- [x] شارات النوع (سلفة/شخصي)
- [x] إجماليات per-client في النهاية
- [x] مشاركة عبر WhatsApp وغيره
- [x] طباعة مباشرة

### تصميم
- [x] واجهة عربية RTL بالكامل
- [x] خط Cairo
- [x] دائن = أخضر ✅ | مدين = أحمر ❌
- [x] Bottom Navigation 5 تبويبات
- [x] IndexedStack (لا يُعاد بناء الصفحات)

---

## ⚠️ ملاحظات مهمة

1. **خط Cairo في الـ PDF**: يُحمَّل من `PdfGoogleFonts.cairoRegular()` — يحتاج إنترنت أول مرة فقط ثم يُخزَّن.

2. **قاعدة البيانات**: تُنشأ تلقائياً عند أول تشغيل في `documents` directory.

3. **الـ BLoC في الـ Routes**: كل صفحة تحصل على BLoC instance جديد من GetIt عبر `MultiBlocProvider` في `onGenerateRoute`.
#   s a r f y a t i - a p p  
 #   s a r f y a t i - a p p  
 