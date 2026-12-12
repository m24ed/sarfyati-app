import '../home/tour_lessons.dart';
import '../home/app_tour.dart';
import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'privacy_page.dart';
import '../../core/widgets/ui_kit.dart';

class AppGuidePage extends StatelessWidget {
  const AppGuidePage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('دليل استخدام صرفيات')),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
            children: [
              for (final chapter
                  in tourLessons.map((lesson) => lesson.chapter).toSet())
                Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SoftCard(
                      child: ExpansionTile(title: Text(chapter), children: [
                        for (final lesson in tourLessons
                            .where((lesson) => lesson.chapter == chapter))
                          _GuideStep(
                              tourLessons.indexOf(lesson) + 1,
                              SolarIconsOutline.infoCircle,
                              lesson.title,
                              '${lesson.body}\n\nمثال عملي: ${lesson.example}'),
                      ]),
                    )),
            ]),
      );
}

class HelpCenterPage extends StatelessWidget {
  const HelpCenterPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('مركز المساعدة')),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
            children: [
              SoftCard(
                  child: ListTile(
                leading: const Icon(SolarIconsOutline.infoCircle),
                title: const Text('الجولة الإرشادية'),
                subtitle: const Text('تعرّف على التطبيق خطوة بخطوة'),
                onTap: () {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                  appTourReplay.value++;
                },
              )),
              const SizedBox(height: 16),
              const SoftCard(
                  child: Column(children: [
                _Faq('هل تعمل البيانات دون إنترنت؟',
                    'يمكنك متابعة البيانات التي سبق فتحها وبعض عمليات التسجيل دون اتصال. تتحدث البيانات عند عودة الإنترنت، بينما يحتاج ترحيل الأموال إلى اتصال لتأكيد الرصيد.'),
                Divider(),
                _Faq('أين أجد صور الفواتير؟',
                    'تظهر الصور داخل قسم فواتير القائمة أو القائمة الفرعية أو المحفظة التي أضيفت إليها.'),
                Divider(),
                _Faq('كيف أتابع دينًا أو قسطًا؟',
                    'افتح المحفظة ثم التخطيط، واختر الديون والأقساط والسلف لتسجيل المدة والتكرار والمدفوع.'),
                Divider(),
                _Faq('كيف أحمي بياناتي؟',
                    'كل مستخدم يقرأ البيانات التي تسمح بها عضويته، وتبقى المحفظة والميزانيات الشخصية خاصة بصاحب الحساب.'),
              ])),
              const SizedBox(height: 16),
              SoftCard(
                  child: InkWell(
                      onTap: () => composeSupportEmail(context),
                      child: const Row(children: [
                        IconBadge(SolarIconsOutline.chatRoundCall,
                            color: AppColors.primary),
                        SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text('تحتاج مساعدة إضافية؟',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w800)),
                              SizedBox(height: 4),
                              Text(
                                  'للتواصل مع المطوّر uxmohamed: uxmohamed0@gmail.com',
                                  style: TextStyle(fontSize: 12))
                            ]))
                      ]))),
            ]),
      );
}

class _GuideStep extends StatelessWidget {
  const _GuideStep(this.number, this.icon, this.title, this.body);
  final int number;
  final IconData icon;
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SoftCard(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(clipBehavior: Clip.none, children: [
          IconBadge(icon, size: 50),
          PositionedDirectional(
              end: -4,
              top: -6,
              child: Container(
                  width: 21,
                  height: 21,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                      color: AppColors.primary, shape: BoxShape.circle),
                  child: Text('$number',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800))))
        ]),
        const SizedBox(width: 14),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text(body,
              style: TextStyle(
                  height: 1.55,
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant))
        ]))
      ])));
}

class _Faq extends StatelessWidget {
  const _Faq(this.question, this.answer);
  final String question;
  final String answer;
  @override
  Widget build(BuildContext context) => ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 12),
          shape: const Border(),
          title: Text(question,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          children: [
            Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(answer,
                    style: TextStyle(
                        height: 1.55,
                        color: Theme.of(context).colorScheme.onSurfaceVariant)))
          ]);
}
