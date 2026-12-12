## متطلب أساسي: Clean Code وتقسيم الصفحات والميزات

أثناء العمل على مشروع **Sarfiyati**، لا أريد أن تستمر الملفات الكبيرة أو الصفحات التي تحتوي على عدد كبير من المسؤوليات داخل ملف واحد.

المشروع يجب أن يتحول تدريجيًا إلى بنية احترافية، واضحة، سهلة القراءة والصيانة، بحيث يستطيع أي مطور جديد فتح المشروع وفهم مكان كل جزء من المنطق دون الضياع داخل ملفات ضخمة.

### 1. تقسيم الصفحات الكبيرة

راجع الصفحات والملفات الكبيرة الموجودة حاليًا، خصوصًا الصفحات التي تحتوي في الملف نفسه على:

- بناء الواجهة.
- إدارة State.
- استدعاءات Repository.
- Business Logic.
- Forms.
- Dialogs.
- Bottom Sheets.
- عمليات مالية.
- Validation.
- Formatting.
- Helpers.
- Widgets كبيرة.
- Filtering أو Sorting.
- Actions متعددة.

لا تترك كل هذه المسؤوليات داخل ملف واحد.

قم بتقسيم الصفحة إلى Components وWidgets وControllers/State وServices أو Use Cases بحسب طبيعة المسؤولية.

مثال تقريبي:

```text
wallet/
├── presentation/
│   ├── pages/
│   │   └── wallet_page.dart
│   │
│   ├── widgets/
│   │   ├── wallet_balance_card.dart
│   │   ├── wallet_transactions_list.dart
│   │   ├── wallet_quick_actions.dart
│   │   ├── wallet_summary_section.dart
│   │   └── wallet_empty_state.dart
│   │
│   ├── forms/
│   │   ├── add_wallet_transaction_form.dart
│   │   └── transfer_money_form.dart
│   │
│   └── controllers/
│       └── wallet_controller.dart
│
├── application/
│   ├── add_transaction.dart
│   ├── transfer_money.dart
│   └── load_wallet_summary.dart
│
├── domain/
│   ├── wallet.dart
│   ├── wallet_transaction.dart
│   └── wallet_errors.dart
│
└── data/
    ├── wallet_repository.dart
    └── wallet_mapper.dart
```

هذا مثال توضيحي فقط. لا تنقل الملفات آليًا إلى هذه البنية إذا لم تكن مناسبة للميزة.

---

## 2. الميزة الكبيرة يجب أن تتجزأ أيضًا

إذا كانت Feature كاملة أصبحت تحتوي على منطق كبير، فلا تضع كل شيء داخل:

```text
feature_page.dart
```

ولا حتى داخل:

```text
feature_controller.dart
```

واحد ضخم.

قسّم الميزة حسب المسؤوليات.

مثلاً Feature الحصالة المشتركة يمكن أن تحتوي على:

```text
shared_savings/
├── presentation/
├── application/
├── domain/
└── data/
```

وفي `application` يمكن أن تكون العمليات منفصلة:

```text
create_savings_jar.dart
add_contribution.dart
withdraw_from_savings.dart
refund_contribution.dart
archive_savings.dart
close_savings.dart
```

بدلاً من Class واحد يحتوي عشرات العمليات غير المرتبطة مباشرة.

---

## 3. Component-Based UI

أي جزء UI يتكرر أو يمثل وحدة بصرية مستقلة يجب التفكير في تحويله إلى Component قابل لإعادة الاستخدام.

أمثلة:

```text
BalanceCard
SectionHeader
AmountField
MoneyInput
TransactionTile
EmptyState
ErrorState
LoadingState
UserAvatar
ClientSelector
DateSelector
CategorySelector
ConfirmationSheet
FinancialSummaryCard
```

لكن:

**لا تنشئ Generic Component ضخم يحتوي عشرات parameters فقط من أجل تقليل التكرار.**

إذا أصبح الـWidget يحتوي مثلًا على عدد ضخم من:

```text
showTitle
showIcon
useSmallLayout
enableAction
enableSecondaryAction
hideBorder
customHeader
customFooter
...
```

فهذا غالبًا يعني أننا صنعنا Component عامًا أكثر من اللازم.

يفضل Components صغيرة وواضحة ذات وظيفة محددة.

---

## 4. لا نقيس جودة التقسيم بعدد الأسطر فقط

لا أريد قاعدة مثل:

> كل ملف أكبر من 300 سطر يجب تقسيمه.

عدد الأسطر وحده ليس معيارًا.

المعيار الحقيقي:

- هل الملف لديه أكثر من مسؤولية؟
- هل من الصعب فهمه دون قراءة جزء كبير منه؟
- هل يحتوي UI + Business Logic + Data Access معًا؟
- هل يحتوي عدة Forms أو Dialogs مستقلة؟
- هل يمكن اختبار جزء منه منفصلًا؟
- هل هناك أجزاء يمكن إعادة استخدامها؟
- هل تغيّر صغير في الميزة يجبرنا على تعديل ملف ضخم؟
- هل يحتاج المطور إلى البحث داخل آلاف الأسطر لمعرفة أين توجد وظيفة محددة؟

إذا كانت الإجابة نعم، قم بالتقسيم.

---

## 5. الفصل بين UI والمنطق المالي

ممنوع أن تحتوي Widget أو Page على تفاصيل مالية حساسة مباشرة مثل:

```text
تغيير الرصيد
إنشاء Ledger Entry
تنفيذ Transfer
خصم مساهمة
إرجاع مبلغ
حساب أثر عملية مالية
```

الواجهة يجب فقط أن:

```text
تعرض State
تجمع Input
ترسل Action
تعرض Result / Error
```

أما العملية المالية فتكون داخل Application/Domain/Data layers المناسبة.

مثال:

```text
UI
↓
Controller / UseCase
↓
Financial Service
↓
Repository
↓
Firestore
```

وليس:

```text
Button.onPressed
↓
FirebaseFirestore.instance...
```

---

## 6. Repository Separation

لا تواصل إضافة مسؤوليات جديدة داخل `AppRepository`.

ابدأ تدريجيًا بفصل المستودعات حسب النطاق:

```text
WalletRepository
ExpenseRepository
SharedSavingsRepository
AccountsRepository
ClientsRepository
DebtsRepository
InstallmentsRepository
GoalsRepository
ReportsRepository
```

لكن حافظ مؤقتًا على `AppRepository` كـFacade أو Compatibility Layer إذا كان ذلك يمنع كسر عشرات الشاشات دفعة واحدة.

لا تنفذ Refactor شاملًا في خطوة واحدة.

---

## 7. GetX يبقى حاليًا

لا تغير GetX لمجرد إعادة التنظيم.

الهدف حاليًا هو:

- تحسين Architecture.
- تقليل Coupling.
- تحسين Readability.
- تحسين Testability.

وليس تبديل State Management.

لكن تجنب الاستخدام العميق والمتكرر لـ:

```dart
Get.find()
```

داخل Domain أو Business Logic.

مرر Dependencies المطلوبة بشكل واضح قدر الإمكان.

---

## 8. Naming Convention واضحة

يجب أن يكون اسم كل ملف/Class قادرًا تقريبًا على شرح وظيفته.

تجنب أسماء عامة مثل:

```text
helpers.dart
utils.dart
manager.dart
service.dart
common.dart
functions.dart
```

إذا كان الملف يحتوي مسؤولية محددة.

استخدم أسماء مثل:

```text
money_formatter.dart
wallet_transaction_mapper.dart
savings_contribution_validator.dart
expense_total_calculator.dart
financial_operation_service.dart
```

---

## 9. Business Logic يجب أن يكون قابلًا للاختبار

أي منطق يتعلق بـ:

- المال.
- الصلاحيات.
- الأقساط.
- السلف.
- الرصيد.
- التحويل.
- الحصالة.
- الأهداف المالية.
- التسويات.
- العمليات الدورية.

يجب ألا يعتمد مباشرة على Widget حتى يمكن اختباره Unit Test.

---

## 10. Models Typed وليس Map عشوائي

في المناطق المهمة لا تستخدم:

```dart
Map<String, dynamic>
```

كواجهة بين طبقات النظام إلا في طبقة التحويل المباشرة من وإلى Firestore.

يفضل:

```dart
WalletTransaction
Money
FinancialOperation
LedgerEntry
SavingsContribution
AccountMembership
```

مع Mappers واضحة.

---

## 11. Shared Components ولكن بدون Overengineering

إذا ظهر نفس UI أو Pattern في مكانين أو ثلاثة وكان سلوكه متطابقًا تقريبًا، استخرجه.

لكن لا تستخرج Component قبل أن تتأكد أن هناك تشابهًا حقيقيًا.

الأولوية:

```text
Clarity > Reuse
```

وليس:

```text
Reuse at all costs
```

---

## 12. Feature Isolation

أريد عند فتح أي Feature أن يستطيع المطور فهم معظم ما يتعلق بها من مجلدها، دون القفز بين عشرات المسارات غير المرتبطة.

مثلاً:

```text
features/
├── wallet/
├── expenses/
├── savings/
├── reports/
├── goals/
├── debts/
└── clients/
```

ويكون داخل كل Feature ما يخصها قدر الإمكان.

الأجزاء المشتركة فعلًا فقط تذهب إلى:

```text
core/
```

---

## 13. Core لا يتحول إلى سلة لكل شيء

لا تنقل أي كود لا تعرف أين تضعه إلى:

```text
core/
```

`core` يجب أن يحتوي فقط على أشياء مشتركة حقيقية مثل:

```text
core/
├── finance/
│   ├── money.dart
│   ├── operation_id.dart
│   └── financial_errors.dart
│
├── session/
├── network/
├── errors/
└── telemetry/
```

---

## 14. Refactor تدريجي وآمن

عند تقسيم أي صفحة كبيرة:

1. افهم سلوكها الحالي.
2. شغّل اختبارات الميزة الحالية.
3. استخرج جزءًا واحدًا فقط.
4. شغّل الاختبارات.
5. تأكد أن السلوك لم يتغير.
6. انتقل للجزء التالي.

لا تجمع في Commit واحد:

```text
Refactor
+ UI redesign
+ Data migration
+ Business logic changes
```

هذه يجب أن تكون مراحل منفصلة.

---

## 15. Definition of Done لأي Refactor

لا تعتبر إعادة تنظيم ملف ناجحة فقط لأنه أصبح أصغر.

يجب التأكد من:

- نفس الوظائف السابقة تعمل.
- نفس البيانات تُقرأ وتُكتب.
- لا توجد تغييرات غير مقصودة في الصلاحيات.
- الاختبارات السابقة تمر.
- توجد اختبارات للأجزاء الجديدة عند الحاجة.
- Dependency direction أصبح أوضح.
- الملف أصبح أسهل للفهم.
- أسماء الملفات/classes واضحة.
- لا يوجد Duplicate Logic جديد.
- لا يوجد Generic Component مبالغ فيه.
- لا توجد Circular Dependencies.
- لا يوجد Business Logic مالي داخل Widgets.

---

# الهدف النهائي

أريد مشروع **Sarfiyati** أن يصل تدريجيًا إلى مستوى Production-Grade Clean Code.

يجب أن يستطيع مطور جديد فتح المشروع والقول:

> المحفظة هنا.  
> عملياتها المالية هنا.  
> واجهتها هنا.  
> مستودع البيانات هنا.  
> نماذجها هنا.  
> اختباراتها هنا.

بدل فتح ملف يحتوي 1500–3000 سطر والبحث داخله عن مكان تنفيذ وظيفة معينة.

لا نريد فقط تطبيقًا يعمل.

نريد:

**تطبيق يعمل + كود مفهوم + قابل للاختبار + قابل للصيانة + قابل للتوسع + سهل التسليم لأي مطور آخر.**

نفذ هذا التحسين تدريجيًا أثناء مراحل تطوير المشروع، ولا تقم بإعادة كتابة شاملة أو Refactor جماعي غير آمن.