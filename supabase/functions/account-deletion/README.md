## الحالة النهائية المعتمدة — 1 أكتوبر 2026

تم تفعيل الحذف المالي التلقائي على الإنتاج. السر FIREBASE_SERVICE_ACCOUNT_JSON محفوظ واتصال Firebase متحقق. دالة account-deletion إصدار 4 نشطة؛ enabled=true وtest_only=false، والمجدول نشط كل دقيقة بمهلة 30 ثانية. فهرس المهام READY وأقفال الحذف المنشورة تطابق المصدر المتوافق مع الإنتاج.

اكتمل اختبار حي بحسابات مؤقتة: رفض غير المالك، قبول المالك وتكرار الطلب، حذف البيانات المتفرعة والصور والدعوات والروابط، ثم جولة التحقق التلقائية بعد عشر دقائق. بقي الحساب المجاور وصورته وهوية المشارك سليمة. نُظفت تجهيزات الاختبار وأكد SQL عدم بقاء صورها. فحص أمان Supabase بلا ملاحظات؛ التحليل و151 اختبار Flutter نجحت.

APK الجاهز: output/sarfiyat-2.4.11-33-auto-delete.apk، إصدار 2.4.11+33. لم يُثبت على الهاتف ولم يُرفع إلى Google Play. تأكيد واحد من المالك يبدأ المهمة؛ تستمر بعد إغلاق التطبيق، ويظهر اكتمالها بعد تأكيد الخادم. مسار الدعم اليدوي للحساب المالي ملغى. ACCOUNT_DELETION_ENABLED غير مستخدم، والتفعيل عبر جدول خادمي محمي فقط.

Firebase يبقى على Spark. قواعد السجل المالي الكامل لم تُنشر؛ هذه الدفعة نشرت أقفال الحذف فقط. لا تعد تشغيل functions/account-deletion-setup.sql لأنه يعطل المجدول في نهايته. راجع docs/ACCOUNT_DELETION_OPERATIONS_AR.md للصيانة.

---

## سجل المراحل السابقة — لا يمثل الحالة الحالية

# Automatic financial account deletion — hosted acceptance in progress

Latest activation: version 4 uses `public.account_deletion_settings`, protected
by RLS, revoked client grants and explicit service-role policies. Firebase's
service-account JSON is saved in Edge Function secrets and hosted connectivity
passed. The old `ACCOUNT_DELETION_ENABLED` environment flag is no longer used.
Settings are currently enabled only for the disposable acceptance account;
`test_only=true` prevents deletion of every other account. Cron is active and
returning 200 with a 30-second request timeout. The account-job index is READY.
Production-compatible account locks were deployed separately from the staged
financial ledger rules. The first live cleanup passed; the automatic ten-minute
verification pass is still being observed. Do not disable test scope yet.

Version 1 is deployed. Hosted startup returned 503 `not_configured`, confirming
the dependency bundle loads and the activation gate prevents execution. Full
Firestore/admin/storage runtime remains unverified until credentials are set.
Eleven emulator cleanup tests, handler authorization checks, 151 Flutter tests
and Flutter analysis passed. The SQL scheduler is now configured INACTIVE,
with its token in Vault and service-only validation verified. The new index
was created in Firestore; last observed state is CREATING. Credential setup,
production locks, hosted acceptance and actual activation are still pending.

The owner confirms once in Flutter. `account-deletion` validates their Firebase
ID token including revocation and verifies `ownerUid` in a Firestore transaction.
It creates a durable job and tombstone, then uses the existing cleanup core:
all participant images under the exact account prefix, all nested Firestore
collections (including orphaned subcollections), invitations and profile links.
Participants' login identities and unrelated accounts are preserved.

The response never claims completion after a partial cleanup. Supabase Cron
retries unfinished jobs and runs the second storage pass after ten minutes;
closing the app does not cancel the job. The worker only processes account jobs
explicitly marked for Supabase execution. Its cron token is generated inside
Vault and its validation RPC is callable only by the service role.

## Required activation

1. Keep `FIREBASE_SERVICE_ACCOUNT_JSON` in Supabase Edge Function secrets using
   credentials for `sarfiyat-app` with Firestore administrative access and legacy
   Storage access if that bucket exists. Never put credentials in Flutter, Git,
   logs or chat. Current developer CLI credentials are not a hosted credential.
2. Preserve `verify_jwt=false`: it verifies Firebase users itself
   and validates the separate cron token through a service-only RPC. Include
   all three relative `.js` modules. The startup check is verified on hosted Deno;
   authenticated administrative operations still require acceptance testing.
3. Deploy the Firestore index on `_deletion_jobs` for
   `executionEnvironment ASC, status ASC`, and wait until ready.
4. Publish compatible account deletion locks before activation. The
   `_deletion_accounts` tombstone must deny every client write in that account,
   including recreating the root; receipt access must observe the same lock.
   Coordinate with the compatible Flutter release; do not publish unrelated
   ledger restrictions against old app versions.
5. The scheduler setup is already applied. Do not rerun
   `functions/account-deletion-setup.sql` after activation: it intentionally
   disables the scheduler at the end. Enable settings and remove test scope
   only after confirming the lock rules and full disposable acceptance.
   Existing Supabase storage secrets are reused. No local storage secret is
   needed for this hosted endpoint. Firebase remains on Spark.
6. Run disposable hosted acceptance: non-owner rejection, recursive metadata
   and storage deletion (including participant files and adjacent prefixes),
   concurrent upload, repeated confirmation, network interruption, app closure,
   worker restart and automatic second pass. Verify no fixture objects remain.

Do not ship the previous manual-support APK as this version. A new build and
two-device acceptance are required after the endpoint is activated.
