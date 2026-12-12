import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_models.dart';
import '../../core/widgets/ui_kit.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_repository.dart';
import '../../core/errors/save_error_message.dart';
import 'presentation/widgets/savings_purpose_icon.dart';

import 'presentation/actions/savings_jar_editor.dart';
import 'presentation/pages/savings_detail_page.dart';
export 'presentation/pages/savings_detail_page.dart';

// Preserve existing imports while callers migrate to feature-specific files.
export 'presentation/forms/savings_member_form.dart';
export 'presentation/forms/savings_contribution_form.dart';
export 'presentation/widgets/savings_form_frame.dart';
export 'presentation/forms/savings_jar_form.dart';
export 'presentation/widgets/savings_purpose_icon.dart';

class SharedSavingsPage extends StatefulWidget {
  const SharedSavingsPage({super.key});
  @override
  State<SharedSavingsPage> createState() => _SharedSavingsPageState();
}

class _SharedSavingsPageState extends State<SharedSavingsPage> {
  final repo = Get.find<SavingsRepository>();
  late final owner = repo.currentUser!.uid;
  late final owned = repo.watchOwnedSavings(owner);
  Stream<List<SharedSavings>>? joined;
  String? joinedEmail;
  bool refreshing = false;
  @override
  void initState() {
    super.initState();
    setJoined();
  }

  void setJoined() {
    final user = repo.currentUser;
    final email =
        user?.emailVerified == true ? savingsEmail(user?.email ?? '') : '';
    if (email != joinedEmail) {
      joinedEmail = email;
      joined =
          email.isEmpty ? Stream.value([]) : repo.watchJoinedSavings(email);
    }
  }

  Future<void> refreshEmail() async {
    if (refreshing) return;
    setState(() => refreshing = true);
    try {
      await repo.refreshVerification();
      if (mounted) setState(setJoined);
    } catch (e) {
      showFailure(saveErrorMessage(e));
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  Future<void> verifyEmail() async {
    try {
      await repo.sendVerification();
      showSuccess('أرسل رابط التحقق إلى بريدك. افتحه ثم اضغط تحديث التحقق.');
    } catch (e) {
      showFailure(saveErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('الحصالة المشتركة')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () => showSavingsJarEditor(context, repo),
          icon: const Icon(Icons.add),
          label: const Text('حصالة جديدة')),
      body: StreamBuilder(
          stream: repo.authChanges,
          builder: (context, auth) {
            if (repo.currentUser?.uid != owner) {
              return const Center(
                  child: Text('أعد فتح الصفحة بعد تسجيل الدخول'));
            }
            return StreamBuilder<List<SharedSavings>>(
                stream: owned,
                builder: (context, own) => StreamBuilder<List<SharedSavings>>(
                    stream: joined,
                    builder: (context, shared) {
                      if (own.hasError || shared.hasError) {
                        return const EmptyState(
                            icon: Icons.cloud_off,
                            title: 'تعذر تحميل الحصالات',
                            message:
                                'تحقق من الاتصال والصلاحية ثم أعد فتح الصفحة.');
                      }
                      if (!own.hasData || !shared.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final jars = <String, SharedSavings>{
                        for (final j in [...own.data!, ...shared.data!]) j.id: j
                      }.values.toList()
                        ..sort((a, b) {
                          if (a.archived != b.archived) {
                            return a.archived ? 1 : -1;
                          }
                          return a.title.compareTo(b.title);
                        });
                      return ListView(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
                          children: [
                            Container(
                                padding: const EdgeInsets.all(22),
                                decoration: BoxDecoration(
                                    gradient: const LinearGradient(colors: [
                                      Color(0xff254d67),
                                      Color(0xff327f88)
                                    ]),
                                    borderRadius: BorderRadius.circular(24)),
                                child: const Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.groups_rounded,
                                          color: Colors.white, size: 36),
                                      SizedBox(height: 12),
                                      Text('نجمع اليوم… ونحققها سويّة',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 23,
                                              fontWeight: FontWeight.bold)),
                                      SizedBox(height: 8),
                                      Text(
                                          'حصالة للسفر والمناسبات والمشاريع وكل هدف مشترك',
                                          style:
                                              TextStyle(color: Colors.white70))
                                    ])),
                            const Padding(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                child: Text(
                                    'كل مساهمة جديدة تُخصم من محفظة صاحبها. المالك يمول المشاركين الافتراضيين من محفظته.')),
                            if (repo.currentUser?.emailVerified != true)
                              SoftCard(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    const Text(
                                        'أكد بريدك لتظهر الحصالات التي أضافك الآخرون إليها.'),
                                    Wrap(spacing: 8, children: [
                                      TextButton(
                                          onPressed: verifyEmail,
                                          child:
                                              const Text('إرسال رابط التحقق')),
                                      TextButton(
                                          onPressed:
                                              refreshing ? null : refreshEmail,
                                          child: const Text('تحديث التحقق'))
                                    ])
                                  ])),
                            if (jars.isEmpty)
                              const Padding(
                                  padding: EdgeInsets.all(30),
                                  child: Text(
                                      'ابدأ بحصالة خاصة بك، وأضف المشاركين عندما تكون جاهزًا.',
                                      textAlign: TextAlign.center)),
                            ...jars.map((jar) => Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: SoftCard(
                                    onTap: () => Get.to(
                                        () => SavingsDetailPage(id: jar.id)),
                                    child: Row(children: [
                                      Icon(savingsIcon(jar.purpose),
                                          size: 34,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary),
                                      const SizedBox(width: 12),
                                      Expanded(
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                            Text(jar.title,
                                                style: const TextStyle(
                                                    fontSize: 19,
                                                    fontWeight:
                                                        FontWeight.bold)),
                                            Text(
                                                '${savingsPurposes[jar.purpose]} • ${jar.ownerUid == owner ? 'أنت المالك' : 'مشتركة معك'}'),
                                            Text(
                                                '${1 + jar.emails.length + jar.virtualMembers.length} مشارك${jar.archived ? ' • مؤرشفة' : ''}')
                                          ])),
                                      const Icon(Icons.chevron_left)
                                    ])))),
                          ]);
                    }));
          }));
}

Future<void> editSavings(BuildContext context, [SharedSavings? jar]) =>
    showSavingsJarEditor(context, Get.find<SavingsRepository>(), jar);
