# الميزات ونموذج البيانات

## قاموس المنتج

| المصطلح | المعنى |
|---|---|
| الحساب المالي | مساحة عمل يملكها مستخدم وتحتوي العملاء والقوائم والصناديق والسلف. |
| العميل | شخص ضمن حساب، قد يكون مستخدمًا مرتبطًا بالبريد/UID أو سجلًا افتراضيًا. |
| القائمة | مجموعة صرفيات عامة أو خاصة داخل حساب. |
| القائمة الفرعية | تقسيم اختياري لقائمة، غالبًا لتجميع مصروفات عميل أو مشارك. |
| السلفة | مبلغ ممنوح لعميل أو مبلغ مستلم إلى الحساب. |
| الصندوق | رصيد داخل حساب؛ للمستخدم المرتبط صندوقه الخاص. |
| المحفظة | رصيد شخصي مستقل عن الحسابات، تحت المستخدم نفسه. |

## الميزات حسب الوحدة

### الحسابات والقوائم

- إنشاء وتعديل وأرشفة وحذف الحسابات للمالك.
- إنشاء قائمة `regular` أو `private`، وتعديلها وترتيبها وإضافة مشاركين أو حذفهم.
- قوائم فرعية قابلة للترتيب مع مشاركين مستقلين.
- مصروفات ببيانات: الاسم، الكمية، سعر الوحدة، الإجمالي، التاريخ، الطرف، القائمة/القائمة الفرعية، والصندوق.
- تسوية مصروف خاص وإنشاء/حذف العمليات المرتبطة بهما معًا.

### العملاء والسلف والصناديق

- دليل عملاء للمستخدم ثم ربط العميل بحساب محدد.
- عرض ملخص العميل عبر الحسابات: السلف، المصروفات، المتبقي، وعدد القوائم.
- سلف ممنوحة ومستلمة، مع ربط سلفة العميل بالـ UID والصندوق عند الحاجة.
- صناديق متعددة للحساب؛ المالك يرى الجميع، والمستخدم المرتبط يرى صندوقه فقط.

### المحفظة والتقارير

- المحفظة تحت `users/{uid}`: إيداعات، تحويلات إلى صندوق، قوائم مشتريات، ومصروفات محفظة.
- تقارير ملخص الصرف وقوائم الحساب والعملاء والمحفظة بصيغة PDF.

## شجرة Firestore

```text
users/{uid}
  wallets/{walletId}
    transactions/{transactionId}
    lists/{listId}
    expenses/{expenseId}

public_profiles/{emailKey}
account_invites/{emailKey_accountId}
client_links/{linkId}                 # موجود في القواعد للتوافق

accounts/{accountId}
  clients/{clientId}
  lists/{listId}
    sublists/{sublistId}
  expenses/{expenseId}
  treasuries/{treasuryId}
    transactions/{transactionId}
  advances/{advanceId}
  operations/{operationId}
```

## الحقول الجوهرية

| المستند | حقول مهمة |
|---|---|
| `users` | `uid`, `name`, `email`, `role`, `accountIds`, `clientIds`, `photoUrl` |
| `accounts` | `ownerUid`, `ownerName`, `archived`, `totalExpenses`, `summaryClosed`, `finalSummary` |
| `lists` | `kind`, `createdByUid`, `total`, `participantEmails`, `participantClientIds`, `sortOrder` |
| `sublists` | `listId`, `createdByUid`, `total`, المشاركون، `sortOrder` |
| `expenses` | `itemName`, `unitPrice`, `quantity`, `total`, `date`, `createdByUid`, `listId`, `sublistId`, `treasuryId`, `operationId` |
| `treasuries` | `name`, `ownerUid`, `balance` |
| `advances` | `amount`, `direction`, `clientId`, `clientUid`, `treasuryId`, `createdByUid` |
| `operations` | `amount`, `type`, `category`, `direction`, `createdByUid`, `treasuryId` |

التمثيل الدقيق للنماذج موجود في `lib/core/models/domain_models.dart`. لا تعتمد فقط على هذا الجدول عند إضافة حقل جديد.

## الصلاحيات والرؤية

- مالك الحساب يقرأ ويعدل كامل الحساب.
- المستخدم المرتبط يجب أن يكون `accountId` ضمن `users/{uid}.accountIds`.
- المستخدم المرتبط يرى القوائم التي أنشأها أو التي يشارك فيها ببريده، ويرى إدخالاته فقط؛ المالك يرى كامل الإدخالات.
- المستخدم المرتبط يدير صندوقًا يملكه فقط، ويستطيع إنشاء بيانات ذات `createdByUid` مساوٍ له ضمن السياق المسموح.
- بيانات المحفظة خاصة بمالك `users/{uid}` فقط.

هذه شروط موجودة في firestore.rules، لكن تدقيق 2026-09-17 كشف أن accountIds ذاتية التعديل، فلا تعد حماية كافية. المستند المقروء يكشف كل حقوله بما فيها الإجماليات. انظر PERMISSIONS.md وAUDIT_AR.md قبل أي توسعة.

## الحسابات المالية المهمة

- إجمالي المصروف = `unitPrice × quantity` ويُخزن في `total`.
- ملخص صندوق التقارير = السلف المستلمة − إجمالي المصروفات المرئية.
- المتبقي للعميل يتحدد من السلف المنسوبة له والمصروفات المنسوبة له عبر القوائم/القوائم الفرعية وفق دوال `domain_models.dart` و`financial_calculations.dart`.
- الرصيد لا يعدّل من واجهة بشكل منفصل عن العملية التي ولدته إلا من خلال دوال المستودع المخصصة.

## مرفقات الفواتير
أضيفت صور الفواتير للقوائم الرئيسية والفرعية والمحفظة الشخصية وقوائمها، مع اختيار صورة وماسح Android ومعاينة وحذف.
تفاصيل الحقول والصلاحيات ومتطلبات تفعيل التخزين في [دليل الفواتير](RECEIPTS_AR.md).


## تحديث الواجهة والتخطيط المالي 2.2

- التنقل الحالي أربعة تبويبات: الرئيسية، الحسابات المالية، المحفظة، وحسابي. التقارير شاشة مستقلة؛ وصفها تبويبًا خامسًا يخص ترتيبًا سابقًا.
- الرئيسية لوحة معلومات سريعة تجمع رصيد الصندوق والمحفظة والصرفيات وعمليات اليوم والنشاطات الحديثة.
- أضيفت اقتراحات محلية قابلة للتفسير لملخص اليوم، المصروف الكبير، الصندوق السالب، واقتراح تصنيف أولي. لا تُنفذ الاقتراحات أي كتابة مالية تلقائية.
- انتقلت بطاقات الصندوق وخلاصة الصرفيات إلى الحسابات المالية، وتعرض بطاقة الحساب رصيد الصندوق والخلاصة.
- المحفظة تبويب رئيسي مستقل وفيه المشتريات والحركات والتخطيط والديون والأقساط.
- أضيفت ميزانيات أسبوعية وشهرية وعمليات دورية من أنواع المصروف والإيراد، وتُزامن تحت محفظة المستخدم الشخصية.
- التقارير تعرض لوحة شهرية ومقارنة ستة أشهر وتدفقًا متوقعًا واستثناءات تحتاج مراجعة.
- حسابي يحتوي على دليل استخدام ومركز مساعدة وإعدادات ومشاركة مستقبلية.

### بيانات التخطيط الجديدة

```text
users/{uid}/wallets/personal/budgets/{budgetId}
users/{uid}/wallets/personal/recurring/{recurringId}
```

تقتصر القراءة والكتابة على صاحب `uid` وفق `firestore.rules`.

## مرجع FEATURES + DATABASE — تحديث تدقيق 2026-09-17

هذه الوثيقة القائمة تغطي الميزات وقاعدة البيانات معًا بدل إنشاء FEATURES.md وDATABASE.md مكررين. [تقرير التدقيق](AUDIT_AR.md) يطابق كل طلب مع الموجود. **كل ما تحت المخطط المقترح أدناه ينتظر الموافقة ولم ينفذ.**

### استكمال الشجرة الحالية

```text
users/{uid}
  customerDirectory: Array<Map>       # دليل العملاء داخل المستند
  debts/{id}                          # دين أو سلفة شخصية
  installments/{id}
  wallets/personal
    balance, dataVersion
    budgets/{id}
    recurring/{id}
    receipts/{id}
    lists/{listId}/receipts/{id}
accounts/{accountId}/lists/{listId}
  receipts/{id}
  sublists/{sublistId}/receipts/{id}
```

| المجموعة | الحقول الجوهرية الإضافية |
|---|---|
| debts | ownerUid, partyName, amount, direction, type, startDate, durationMonths, intervalMonths, paidInstallments, lastPaymentAt, notes |
| installments | ownerUid, itemName, merchantName, totalAmount, downPayment وحقول الجدولة والدفعات |
| budgets | ownerUid, amount, period, startsAt, category؛ الشهر الحالي 30 يومًا |
| recurring | ownerUid, title, amount, kind, frequency, nextDate, category, active؛ خطة وليست دفعًا تلقائيًا |
| receipts | createdByUid, name, contentType, size, createdAt, status=uploading/ready؛ الصورة في Supabase |
| wallet expenses | walletTransactionId يربط المصروف بالحركة |
| wallet transactions | type, amount, date, accountId/treasuryId/relatedOperationId للتحويل، expenseId/listId للمصروف |
| advances | operationId, transactionId عند توفره، clientTreasuryId وcreditedTreasuryUid/creditedAt للربط المتأخر |

العلاقات معرفات منطقية، وليست Foreign Keys SQL. لا يوجد تحقق FK أو CHECK أو UNIQUE عابر للمجموعات تلقائيًا. الفهارس المحلية المركبة: lists(kind,createdByUid) وexpenses(listId,sublistId,createdByUid). لا نستنتج منها فهارس الإنتاج. SQLite يحتوي collection_cache(cache_key,item_id,payload,updated_at) بمفتاح مركب وفهرس cache_key/updated_at؛ لا جداول مالية فيه. SQL الوحيد في supabase ينشئ حاوية الصور الخاصة.

## المخطط المقترح

### تعديل الموجود

| المسار | التعديل الإضافي المقترح |
|---|---|
| users | accountIds/clientIds فهرس عرض موثوق التحديث فقط؛ تبقى بيانات الملف والدليل |
| accounts | schemaVersion, permissionVersion؛ فصل الإجماليات الحساسة عن المستند المشترك |
| lists/sublists | participantUids/scopes موثوقة، مع بقاء قراءة legacy أثناء انتقال مضبوط؛ فصل totals الحساسة |
| expenses/operations/transactions/advances | amountMinor, currency, scale، categoryId للمصروف، traceId/commandId، originRef/sourceRef/destinationRef حسب النوع، revision/status وحقول التدقيق الناقصة |
| wallets/treasuries | balanceMinor, reservedMinor, revision؛ كتابة الرصيد خادمية بعد الانتقال؛ goalId اختياري للصندوق المخصص |
| budgets/recurring | categoryId، calendarPeriod/timezone؛ occurrenceId للدفعة الدورية عند تأكيدها فقط |
| debts/installments | payments فعلية وpaidAmountMinor مشتق؛ إبقاء paidInstallments القديم دون اختلاق تواريخ |
| receipts | إعادة استخدام الشكل والخدمة والحاوية، وتمديد scope للملاحظات مع صلاحية خاصة بكل فعل |

لا إسقاط فوري لـdouble أو للحقول القديمة. تثبت scale بعد جرد الكسور، وتراجع المبالغ التي لا تتحول بدقة. categoryId يبدأ بقاموس ثابت مع uncategorized؛ لا ننشئ جدول categories قبل الحاجة إلى فئات مخصصة.

### المجموعات الجديدة وأسبابها

| المسار | الحقول والقيود |
|---|---|
| accounts/{a}/members/{uid} | role/status/scopes/canReadOthers/canManageMembers/permissionVersion؛ عضوية واحدة لكل UID، كتابة موثوقة فقط |
| accounts/{a}/summaries/{scopeId} | إجماليات مشتقة بصلاحية مالك أو نطاق محدد، ليست مالًا جديدًا |
| financial_commands/{commandId} | actorUid, scope, type, payloadHash, status, traceId, resultRefs؛ خادمي مغلق افتراضيًا، API حالة الأمر للفاعل فقط |
| accounts/{a}/audit_events/{id} وusers/{u}/audit_events/{id} | actorUid, action, entityRef, revision, traceId, occurredAt، فروق محدودة؛ append-only خادمي |
| users/{u}/goals/{g} وaccounts/{a}/goals/{g} | نموذج واحد FinancialGoal؛ name, description, icon, targetAmountMinor, currentAmountMinor مشتق، startDate, targetDate, type, status, priority, currency، linkedWalletRef/treasuryRef/debtRef اختياري |
| …/goals/{g}/members/{uid} | للمشترك فقط: role/status وسياسة إظهار المساهمات؛ لا نسخ roster الحساب تلقائيًا |
| …/goals/{g}/contributions/{id} | contributorUid, amountMinor, occurredAt, fundingCommandId opaque, status, reversalOf؛ posted مرة واحدة، مرجع مصدر المحفظة الخاص يبقى في command محجوب |
| users/{u}/notes/{n} وaccounts/{a}/notes/{n} | title/body، type=text/checklist، items بمعرفات ثابتة، pinned، reminderAt، linkedEntity{type,id,scope}، visibility؛ مرجع لا يوسع نطاق القراءة |
| …/notes/{n}/receipts/{id} | اختياري لاحقًا، صور مدعومة فقط عبر الخدمة القائمة وسياسات محدثة |
| users/{u}/templates/{t} | title, description, version, scopeKind, items[{id,name,kind,sortOrder,parentId}]؛ مصفوفة محدودة الحجم بدل template_items أولًا |
| users/{u}/challenges/{c} | period, startsAt/endsAt, rule, target, baseline, categoryId, progress مشتق, status, streak, successCount, ruleVersion |
| …/challenges/{c}/period_results/{periodKey} | نتيجة completed/failed مرة واحدة للفترة، progress, sourcesVersion؛ المصدر لحساب streak والإنجازات |
| accounts/{a}/lists/{l}/splits/{expenseId} | مصروف قائم واحد، method، participants[{uid أو clientId,paidMinor,assignedMinor,weight}]، revision؛ مجموع الحصص=المصروف، حد لعدد المشاركين |
| accounts/{a}/settlements/{id} | from/to participantRefs، participantUids للبحث عند الحاجة، amountMinor, splitRefs, state, occurredAt, commandId أو externalPaymentRef؛ لا مصروف جديد |
| users/{u}/debts/{d}/payments/{id} و…/installments/{i}/payments/{id} | amountMinor, paidAt, commandId أو external=true، reversalOf؛ دفعة خارجية لا تخصم محفظة |

حقول مشتركة للمستندات الجديدة القابلة للتعديل: schemaVersion, createdAt, updatedAt, createdByUid؛ archivedAt/deletedAt عند الحاجة. الأوامر والتدقيق لا يحذفهما العميل. تحقق المراجع والعملة والوجود والنطاق داخل القواعد/الخادم قبل الحفظ؛ لا يكفي string يشبه المسار. معرفات deterministic للأوامر والدفعات والفترات مع transaction بدل UNIQUE التقليدي.

### عدم التكرار والخصوصية

- الحصالة = هدف مشترك + صندوق مخصص من نموذج الصناديق القائم + مساهمات مرجعية. لا saving_pots برصيد مكرر، ولا transactions عامة تنسخ المال الموجود.
- الهدف الشخصي تخصيص، لا خصم جديد ولا موجود نقدي مستقل. أهداف خفض الإنفاق وسداد الدين لها قواعد تقدم مختلفة عن الادخار.
- المساهمة التي يسمح بقراءتها جماعيًا لا تحتوي walletRef أو رصيد مصدرها. own-contributions queries للمستخدم العادي؛ إجمالي الهدف مستند مشتق مسموح. التفاصيل الخاصة في command محمي.
- Calendar/Timeline/Journey تستخدم FinancialEvent DTO مشتقًا من المصادر؛ audit_events تاريخ تعديلات وليس سجل مصروفات إضافيًا. لا financial_events نقدية مكررة.
- achievements مشتقة من period_results أولًا. Insights محسوبة عند القراءة؛ إن احتجنا persistence تستخدم users/{u}/insights/{fingerprint} بـpriority/evidenceRefs/expiresAt/dismissedAt.
- scenarios اختيارية في users/{u}/scenarios/{id}: inputs/assumptions/asOf/resultVersion؛ لا قيود نقدية. لا حاجة vector DB أو دردشة محفوظة افتراضيًا.

### عقد الميزات

Goals تدعم personal/shared، emergency/debt/purchase/saving/reduction/custom؛ النوع والغرض منفصلان عن نطاق المشاركة. progress والمتبقي والمدة والادخار المطلوب أسبوعيًا وشهريًا من قواعد [FINANCIAL_LOGIC](FINANCIAL_LOGIC.md). status active/completed/paused/cancelled ومؤشر overdue مشتق؛ priority low/normal/high. currentAmount ليس حقلًا يكتبه المستخدم بحرية؛ derive من المساهمات/الدفعات/قياس الخفض المؤكد.

Challenges يومية/أسبوعية/شهرية/custom بحد مصروف أو توفير مبلغ أو نسبة أو عدم صرف على فئة، مع baseline وقاعدة مجمدة للفترة. absent data ليست نجاحًا تلقائيًا؛ مجموعات الاختبارات تغطي pause/late sync/reversal ومنع تكرار achievement.

Notes ترتبط بـAccount/Wallet/Fund/Expense/Customer/Goal/Debt/Advance/Financial List، أو بلا مرجع. الشخصية لا تصبح مشتركة لمجرد رابط؛ المشتركة تتبع تقاطع أذونات الملاحظة والمرجع. reminderAt وحده ليس notification scheduler.

القوالب النظامية asset JSON versioned: المصروفات الشهرية، الأسرة، السفر، الزواج، البناء، العمل الصغير، مناسبة، زيارة، مشروع، ميزانية شخصية. قالب السفر: سكن/نقل/طعام/تذاكر/تسوق/طوارئ/أخرى. المستخدم يضيف ويحذف ويعيد التسمية والترتيب، ويحفظ هيكل حساب كقالب دون نسخ الأموال أو الأشخاص أو الصور. تطبيق القالب له preview ثم أمر idempotent لإنشاء هيكله عبر APIs القائمة.

### استعلامات وفهارس مخططة

| الاستخدام | الفهرس المقترح وفق query النهائية |
|---|---|
| تاريخ المستخدم بالحساب | operations: createdByUid + date + documentId؛ المالك date + documentId؛ cursor pagination |
| مصروفات فترة وفئة | expenses: listId + createdByUid + date؛ categoryId + date ضمن scope مصرح |
| أهداف | status + targetDate؛ createdByUid + status + targetDate إن احتاجه النطاق |
| ملاحظات | createdByUid + pinned + updatedAt؛ linkedEntity.type/id + updatedAt؛ reminderAt |
| مساهمات | contributorUid + occurredAt |
| تقويم | date/paidAt للفعلية؛ nextDate/status للمتوقعة، دون collection-group واسع غير محمي |
| تحديات/تسويات | status + endsAt؛ participantUids array-contains + state + occurredAt |

هذه ليست فهارس منشورة. يثبت ترتيب الحقول واتجاه الفرز وأسماء الحقول في التنفيذ ويختبر query مع قواعده؛ حدود زمنية وصفحات بدل تنزيل تاريخ كامل. Firestore لا يفلتر النتائج المحظورة تلقائيًا.

## خطة ترحيل متوافقة

1. جرد schemas والأرصدة والدعوات ونسخة احتياطية قبل أي ترحيل لاحق؛ لم تفحص بيانات الإنتاج في هذا التدقيق.
2. تثبيت أعضاء موثوقين من owner/invitation لا accountIds وحدها؛ مراجعة المالك للحالات غير المثبتة. فصل الإجماليات قبل كشف المستندات المشتركة.
3. نشر backend وقواعد إضافية ثم نسخة تطبيق وراء feature flags؛ لا fallback يعيد الثغرة. البيانات والمستخدمون محفوظون، وقد يحتاج العميل القديم لتحديث قبل عمليات حساسة.
4. backfill مجزأ بـcheckpoint/schemaVersion وdry-run ومقارنة أرصدة؛ لا reset أثناء القراءة أو عند فشل الشبكة.
5. قارئ متوافق مع الحقول القديمة، وترحيل الكاش المعزول؛ كاتب واحد للمال، وdual-write إن لزم ذري ومحدد المدة.
6. reconciliation للأرصدة والمراجع وعدد السجلات ومجموع الحصص، ثم إطلاق تدريجي؛ rollback للواجهة والflags لا حذف القيود المؤكدة.
7. التاريخ المفقود يوسم legacy/partial؛ لا اختلاق دفعات أو روابط من تشابه المبالغ. أرشفة الكيان المرتبط بقيد بدل محو الدليل.

## إضافة منفذة: الحاسبة

أُضيفت حاسبة محلية لحقول أسعار عناصر القوائم والمحفظة، وصفحة مستقلة ضمن حسابي. التفاصيل في [دليل الحاسبة](CALCULATOR_AR.md). لا تغييرات على البيانات أو الصلاحيات. بقية المخطط ما زالت مقترحات.


## تحسين منفذ: الإضافة السريعة

أصبحت الإضافة السريعة تختار الحساب والقائمة وتفتح نماذج الإدخال القائمة مباشرة، مع إيداع ومشتريات منفصلين واختصار الحاسبة. [تفاصيل الاستخدام والتحقق](QUICK_ADD_AR.md). دون تعديل قاعدة البيانات أو الصلاحيات.


## إضافة الملاحظات الشخصية
أضيفت المجموعة users/{uid}/notes بملكية المستخدم فقط؛ [الحقول والسلوك والاختبارات](NOTES_AR.md). لا ترتبط بالأرصدة أو الحسابات المشتركة.


## دفعات الالتزامات الفعلية
تدعم الديون والأقساط والسلف حقلي payments وpaidBeforeHistory؛ [السلوك والتوافق](COMMITMENT_PAYMENTS_AR.md). المتبقي محسوب من مبالغ الدفعات، مع استثناء الدفعة الأولى من سجل تسديد الأقساط لتجنب احتسابها مرتين.


## التخطيط الشخصي
مجموعة users/{uid}/planner خاصة بصاحبها للأهداف والتوفير والتحديات والمهام. لا تغير الأرصدة المالية. [الحقول والقيود والتذكيرات](PERSONAL_PLANNER_AR.md).


## الحصالات المشتركة
المسار shared_savings/{jarId} ومجموعة contributions التابعة له. [النموذج والعضوية والمساهمات](SHARED_SAVINGS_AR.md). مبالغ السجل مستقلة عن أرصدة المحفظة والحسابات.

