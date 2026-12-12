## الحالة النهائية المعتمدة — 1 أكتوبر 2026

تم تفعيل الحذف المالي التلقائي على الإنتاج. السر FIREBASE_SERVICE_ACCOUNT_JSON محفوظ واتصال Firebase متحقق. دالة account-deletion إصدار 4 نشطة؛ enabled=true وtest_only=false، والمجدول نشط كل دقيقة بمهلة 30 ثانية. فهرس المهام READY وأقفال الحذف المنشورة تطابق المصدر المتوافق مع الإنتاج.

اكتمل اختبار حي بحسابات مؤقتة: رفض غير المالك، قبول المالك وتكرار الطلب، حذف البيانات المتفرعة والصور والدعوات والروابط، ثم جولة التحقق التلقائية بعد عشر دقائق. بقي الحساب المجاور وصورته وهوية المشارك سليمة. نُظفت تجهيزات الاختبار وأكد SQL عدم بقاء صورها. فحص أمان Supabase بلا ملاحظات؛ التحليل و151 اختبار Flutter نجحت.

APK الجاهز: output/sarfiyat-2.4.11-33-auto-delete.apk، إصدار 2.4.11+33. لم يُثبت على الهاتف ولم يُرفع إلى Google Play. تأكيد واحد من المالك يبدأ المهمة؛ تستمر بعد إغلاق التطبيق، ويظهر اكتمالها بعد تأكيد الخادم. مسار الدعم اليدوي للحساب المالي ملغى. ACCOUNT_DELETION_ENABLED غير مستخدم، والتفعيل عبر جدول خادمي محمي فقط.

Firebase يبقى على Spark. قواعد السجل المالي الكامل لم تُنشر؛ هذه الدفعة نشرت أقفال الحذف فقط. لا تعد تشغيل functions/account-deletion-setup.sql لأنه يعطل المجدول في نهايته. راجع docs/ACCOUNT_DELETION_OPERATIONS_AR.md للصيانة.

---

## سجل المراحل السابقة — لا يمثل الحالة الحالية

# Local deletion maintenance — Firebase stays on Spark

Latest user direction: financial-account deletion must be automatic after a
single owner confirmation. Flutter source 2.4.11+33 now calls the hosted
`account-deletion` endpoint. Version 1 is deployed but execution is disabled;
startup was verified with 503 `not_configured`. The owner cleanup port and
existing cleanup core passed 11 emulator tests, and the new handler's auth
checks passed. Hosted Firebase administrative credentials, lock-rule activation,
the new job index, cron setup and full disposable acceptance are still pending.
See `docs/ACCOUNT_DELETION_ACTIVATION_AR.md`. Manual email is no longer the
financial-account flow; the local commands below remain maintenance tools.

The user explicitly chose to keep Firebase on its free plan on 2026-10-01.
Cloud Functions and scheduler deployment were removed from `firebase.json`;
there is no cloud entry point or firebase-functions dependency. No billing
setting, paid service, new administrative key or production data was changed.

## Current status

Update, 2026-10-01: Supabase management access is working. `receipts-storage`
version 5 is deployed with custom Firebase JWT validation (`verify_jwt=false`).
Its source was read back and matched locally. Nineteen handler checks and the
disposable live upload/read/delete/access-removal check passed. Live missing
object handling was repaired; test fixtures were removed. Run the live check
with `node functions/receipt-live-check.cjs`; it creates and cleans only its own
temporary identity, metadata and image using the existing admin login.
Flutter now prepares a manual support email for financial-account deletion;
the direct destructive repository method was removed. This does not accept or
execute deletion automatically. The local storage secret is not configured yet.
Older status bullets below describe the earlier local preparation stage.

- `deletion.cjs` implements resumable cleanup of a financial account or a user.
- `maintenance.cjs` runs on the administrator's machine with the existing
  Firebase CLI login. It creates no service-account keys and prints no tokens.
- Read-only production connectivity succeeded for Firestore and Auth. The old
  Firebase Storage bucket does not exist. This check did not delete data.
- Nine local backend/storage/runner tests passed; Firestore and Auth use real local
  emulators, while Supabase storage/HTTP are controlled test doubles.
- Eleven new deletion-lock checks and the previous rules suite passed.
- The actual receipt Edge handler passed 17 tests, including an access change
  during upload followed by removal of the newly uploaded object.
- The staged rules, indexes and receipt-handler update are NOT deployed yet.
  The Flutter app remains 2.4.9 and uses its existing support-request UI.

## What is deleted

Owned financial accounts and savings jars are removed recursively, including
participants' entries and receipts within them. Participants' personal Auth
identities and unrelated accounts are preserved. Invitations, accountIds,
clientIds and active-account links are cleaned. User deletion also removes the
personal user subtree and public profile. The worker disables and revokes the
user's Auth session first and deletes the identity last.

Financial records in other owners' spaces retain their amounts. Supported
structured identity fields are replaced with a deleted-user marker and sharing
emails removed. Arbitrary text in another owner's records is not rewritten.
Technical job/tombstone identifiers remain to support retries and prevent old
sessions restoring the deleted spaces. Previously downloaded copies on another
person's device cannot be remotely guaranteed erased by this server cleanup.

Images are removed before metadata. Cleanup includes all participant uploaders
under owned prefixes and orphaned uploads. Storage failures stop completion.
The receipt handler rechecks access after an upload and removes the image if
access disappeared. A second cleanup pass after at least ten minutes handles
uploads already in flight. With the LOCAL runner the administrator must resume
this verification pass; there is no automatic scheduler running on Spark.

## Commands

The current development workspace includes Firebase CLI under
`tmp/receipt-rule-tools/node_modules/firebase-tools/lib`. The runner reuses that
CLI's existing authenticated administrator. It does not impersonate an app user.

```text
node functions/maintenance.cjs help
node functions/maintenance.cjs check
node functions/maintenance.cjs plan --uid UID
node functions/maintenance.cjs plan --uid UID --account ACCOUNT_ID
```

`check` and `plan` are read-only. Review a verified support request and the plan
before applying. Configure `RECEIPTS_SERVICE_ROLE_KEY` through a secure local
secret/environment mechanism; never put it in Git or Flutter. The apply/resume
commands refuse to run without it, confirmation of the exact user, a verified
receipt-handler deployment, and a byte-normalized match between deployed and
local Firestore lock rules.

```text
node functions/maintenance.cjs apply --uid UID --confirm-user UID --receipt-handler-verified
node functions/maintenance.cjs apply --uid UID --account ACCOUNT_ID --confirm-user UID --receipt-handler-verified
node functions/maintenance.cjs resume --job JOB_ID --confirm-user UID --receipt-handler-verified
```

A result of `verifying` or `retry` does not mean deletion is complete. Resume
at least ten minutes after the first successful cleanup. Only `complete`
confirms the final cleanup pass and (for a user request) Auth deletion.

## Before real deletion

1. Configure the existing administrative storage key securely in the local
   `RECEIPTS_SERVICE_ROLE_KEY` environment variable. Never paste it into chat
   or commit it. Supabase MCP deployment access now works; deployment and the
   live image checks are complete, but MCP does not supply this local secret.
2. Deploy the tested receipt-handler update, Firestore lock rules and indexes;
   wait for collection-group indexes to be ready.
3. Run end-to-end acceptance with disposable users and images, including the
   second verification pass. Never use a real user's account as a test fixture.
4. Keep the support-request workflow until a free-tier hosted alternative is
   separately implemented and tested. The local runner is admin-operated; it
   does not make deletion automatic inside Flutter.

## Tests

From the workspace root (using the installed Firebase CLI):

```text
firebase emulators:exec --only firestore,auth --config firebase.emulators.json --project demo-deletion-safety "node --test functions/test/*.test.cjs"
firebase emulators:exec --only firestore --config firebase.emulators.json --project demo-deletion-lock "node test/firebase/release_rules_suite.cjs"
node test/firebase/receipt_edge.test.cjs
```

Deletion tests refuse to run without BOTH emulator variables. Storage adapter
tests cover more than one page (205 files), adjacent prefixes, uploader cleanup,
and failure of either backend. Live Supabase storage and large datasets remain
untested. This work does not resolve the separate financial ledger-integrity
finding, multi-device UI acceptance, or Google Play sign-in acceptance.
