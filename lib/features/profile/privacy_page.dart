import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

const supportEmail = 'uxmohamed0@gmail.com';

Future<void> composeSupportEmail(BuildContext context,
    {bool deletion = false,
    String? accountEmail,
    String? financialAccountId,
    String? financialAccountName,
    String? ownerUid}) async {
  final subject = financialAccountId != null
      ? 'طلب حذف حساب مالي في صرفيات'
      : deletion
          ? 'طلب حذف حساب وبيانات صرفيات'
          : 'دعم تطبيق صرفيات';
  final body = financialAccountId != null
      ? 'أطلب حذف الحساب المالي المحدد وكل بياناته المرتبطة، مع الإبقاء على حساب تسجيل دخولي.\nاسم الحساب: ${financialAccountName ?? ''}\nمعرّف الحساب المالي: $financialAccountId\nمعرّف المالك: ${ownerUid ?? ''}\nبريد الحساب: ${accountEmail ?? ''}\nيرجى التحقق من ملكيتي قبل التنفيذ وإبلاغي بحالة الطلب.'
      : deletion
          ? 'أطلب حذف حسابي والبيانات المرتبطة به من تطبيق صرفيات.\nبريد الحساب: ${accountEmail ?? ''}\nيرجى إبلاغي بخطوات التحقق وإتمام الطلب.'
          : 'مرحبًا، أحتاج مساعدة في تطبيق صرفيات:\n';
  final uri = Uri(
      scheme: 'mailto',
      path: supportEmail,
      query:
          'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}');
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!opened && context.mounted) {
    await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('التواصل عبر البريد'),
              content: const Text(
                  'لم يتوفر تطبيق بريد. يمكنك نسخ العنوان وإرسال طلبك من بريد حسابك إلى:\n$supportEmail'),
              actions: [
                TextButton(
                    onPressed: () async {
                      await Clipboard.setData(
                          const ClipboardData(text: supportEmail));
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: const Text('نسخ البريد')),
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('إغلاق'))
              ],
            ));
  }
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key, this.accountEmail});
  final String? accountEmail;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الخصوصية وحذف الحساب')),
        body: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
              children: [
                Text('خصوصيتك في صرفيات',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(
                  'نستخدم بياناتك لتشغيل حسابك وحفظ سجلاتك وتقديم الميزات التي تختارها.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.7,
                      ),
                ),
                const _PrivacySection('البيانات المحفوظة', [
                  'معلومات حسابك الأساسية.',
                  'السجلات المالية والملاحظات التي تضيفها.',
                  'صور الفواتير التي ترفقها باختيارك.',
                ]),
                const _PrivacySection('المشاركة والتحكم', [
                  'لا نقرأ رسائلك أو محتوى بريدك.',
                  'يظهر المحتوى المشترك فقط لمن تسمح لهم.',
                  'يمكنك رفض أذونات الصور والإشعارات الاختيارية.',
                ]),
                const _PrivacySection('حفظ البيانات', [
                  'تبقى بياناتك حتى تحذفها أو تطلب حذف الحساب.',
                  'حذف التطبيق من الهاتف لا يحذف الحساب أو سجلاته.',
                ]),
                const _PrivacySection('حذف الحساب', [
                  'أرسل الطلب من بريد حسابك للتحقق من الملكية.',
                  'يراجع الدعم الطلب قبل تنفيذ الحذف.',
                  'الزر يفتح رسالة جاهزة ولا يرسلها تلقائيًا.',
                ]),
                const SizedBox(height: 20),
                Text('بريد الدعم',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                SelectableText(supportEmail, textDirection: TextDirection.ltr),
                const SizedBox(height: 18),
                FilledButton.icon(
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('طلب حذف الحساب والبيانات'),
                  onPressed: () => composeSupportEmail(context,
                      deletion: true, accountEmail: accountEmail),
                ),
              ],
            )),
      );
}

class _PrivacySection extends StatelessWidget {
  const _PrivacySection(this.title, this.items);
  final String title;
  final List<String> items;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(item, style: const TextStyle(height: 1.6)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ));
}
