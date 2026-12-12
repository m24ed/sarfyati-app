# Batch 2A — Typed Draft + Data Mapper

تاريخ التنفيذ: 25 نوفمبر 2026. النطاق: واجهة حفظ بيانات نموذج الحصالة فقط.

## المسار الحالي

SavingsJarForm → SavingsJarDraft → editSavings → saveSavingsJarDraft →
SavingsJarMapper → saveSavingsJar القديم → المعاملة الحالية / Firestore.

## الملفات ومسؤولية كل منها

### جديدة

- lib/features/savings/domain/savings_jar_draft.dart: بيانات الحصالة القابلة
  للتحرير فقط؛ title وdetail وpurpose وtargetMinor من نوع int وtargetDate
  من نوع DateTime?. بلا Map أو Flutter أو GetX أو Firestore. يعيد استعمال
  amount_parser وقواعد التحقق الحالية، ويحتفظ بترتيب رسائل الأخطاء السابق.
- lib/features/savings/data/savings_jar_mapper.dart: تحويل الحقول الخمسة فقط
  إلى تمثيل التخزين السابق، بما فيه DateTime إلى Timestamp دون تغيير المنطقة
  الزمنية أو تصفير وقت اليوم. لا يضيف بيانات المالك أو العضويات أو أي حقول جديدة.
- test/savings_jar_draft_test.dart: خمسة اختبارات للتطبيع والاختيارات وحدود
  العنوان والمبلغ والرسائل والتقريب.
- test/savings_jar_mapper_test.dart: اختباران لتطابق الحقول وأنواعها والتاريخ
  المحلي وUTC والقيم الاختيارية. الدقة محفوظة حتى microseconds كما سابقًا.
- test/savings_jar_draft_repository_test.dart: ثلاثة اختبارات للإنشاء وإعادة
  المحاولة وتعديل المستند والحفاظ على بياناته القديمة والأرشفة والصلاحية والتحقق.

### معدلة

- presentation/forms/savings_jar_form.dart: callback محدد الأنواع بدل Map؛
  حذف الاستيراد المباشر لـFirestore وبناء Timestamp وشكل المستند من النموذج.
- features/savings/shared_savings_page.dart: توجيه callback الوحيد للنموذج إلى
  saveSavingsJarDraft؛ مسار الأرشفة بقي كما هو.
- data/shared_savings_repository.dart: إضافة مدخل typed صغير يفوض إلى دالة
  الحفظ الموجودة. لا مستودع جديد ولا تغيير للمعاملة أو دمج الحقول.
- data/app_repository.dart: استيراد Draft وMapper لكي تستخدمهما مكتبة part
  الحالية؛ لا مسؤولية نطاق جديدة.
- domain/savings_validation.dart وcore/models/shared_savings.dart: توحيد شرط
  صلاحية الاسم في validSavingsTitle؛ المستند الكامل يحتفظ برسالته القديمة،
  والنموذج يحتفظ برسالته القديمة ويطبق trim قبل الفحص كما سابقًا.
- test/shared_savings_forms_test.dart: استخدام خصائص Draft بدل مفاتيح Map في
  نفس assertions السابقة؛ لم تُحذف شروط النجاح أو تخفف.

## التوافق

الحقول المرسلة لا تزال title وdetail وpurpose وtargetMinor وtargetDate.
المبلغ الفارغ يصبح صفرًا؛ المسافات وحدها تبقى مبلغًا غير صالح؛ التقريب وحد
المبلغ الأعلى عبر savingsMinor لم يتغيرا. التاريخ غير المحدد يُرسل null
صراحة ليبقى حذف الموعد عند تعديل الحصالة ممكنًا.

راجعت كل استدعاءات SavingsJarForm وsaveSavingsJar في lib وtest. النموذج له
مستدعٍ إنتاجي واحد يستعمل للإنشاء والتعديل، وقد حُدّث إلى المسار المحدد الأنواع.
الدالة القديمة Map بقي توقيعها ثابتًا للأرشفة والتوافق؛ دمج بيانات المستند
والمالك والأعضاء وcreatedAt وupdatedAt لم يتغير. اختبار محلي يثبت احتفاظ
المستودع بحقل قديم إضافي عند التعديل؛ لا يعني ذلك السماح بحقول جديدة في Rules.

لم يتغير Firestore schema أو UI أو النصوص أو UX أو Rules أو Ledger أو الخصم.
لم ينفذ سحب أو استرجاع أو فصل صفحة التفاصيل أو نقل قاعدة بيانات أو تغيير GetX.
لم يتغير رقم الإصدار، ولم يُبنَ APK أو يُثبّت شيء وفق نطاق هذه الدفعة.

## الدين المتبقي

- initial في النموذج ما زال SharedSavings القديم؛ الوصول لبياناته وتاريخه
  يمر بصورة غير مباشرة بالنموذج المرتبط بـFirestore. الدفعة أزالت هذا الاعتماد
  من Draft ومن مسار إخراج النموذج، ولم تعِد تصميم نموذج القراءة.
- saveSavingsJar وSharedSavings وبقية النماذج القديمة ما زالت تحتوي Map؛
  بقاؤها يحافظ على الأرشفة ودمج الحقول والتوافق دون توسيع الدفعة.
- تحقق purpose والتفاصيل والمستند الكامل يبقى في validateSharedSavings كما
  سابقًا. Draft يطبق تحقق النموذج السابق فقط؛ الـMapper لا ينسخ التحقق.
- المستودع ما زال extension داخل AppRepository، والتفاصيل ما زالت تجمع
  presentation/state/actions؛ فصلها ليس ضمن Batch 2A.

## التحقق

خط الأساس المعاد تشغيله: 11 اختبار حصالة ناجح. آخر نتيجة كاملة قبل الدفعة:
185 اختبارًا ناجحًا بحسب سجل الدفعة الأولى. بعد الدفعة: 21 اختبار حصالة
ناجحًا، منها 10 جديدة. المجموعة الكاملة بعد الدفعة: 195 اختبارًا ناجحًا.
تحليل lib وtest بلا ملاحظات.

السجلات: tmp/batch2a-before.log وtmp/batch2a-analyze.log وtmp/batch2a-savings.log
وtmp/batch2a-all.log. لا تمثل اختبارات Fake Firestore فحصًا لقواعد الإنتاج.

## الدفعة التالية المقترحة فقط

Batch 2B — فصل Shared Savings Details presentation/state/actions، مع الإبقاء
على نطاق مالي ومخطط بيانات ثابتين. لم يبدأ تنفيذها في هذه الدفعة.
