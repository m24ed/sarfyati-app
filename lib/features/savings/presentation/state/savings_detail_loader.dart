import 'package:flutter/material.dart';
import '../../../../core/widgets/ui_kit.dart';
import 'package:sarfiyat_app/features/savings/domain/savings_models.dart';
import 'savings_detail_data.dart';

/// Subscribe to history only once the jar is available to this session.
class SavingsDetailLoader extends StatelessWidget {
  const SavingsDetailLoader(
      {super.key,
      required this.jarStream,
      required this.entries,
      required this.actor,
      required this.builder});
  final Stream<SharedSavings?> jarStream;
  final Stream<List<SavingsContribution>> entries;
  final String actor;
  final Widget Function(SavingsDetailData) builder;
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SharedSavings?>(
        stream: jarStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const EmptyState(
                icon: Icons.lock_outline,
                title: 'الحصالة غير متاحة',
                message: 'قد يكون الوصول أُلغي؛ أعد فتح قائمة الحصالات.');
          }
          if (snapshot.connectionState == ConnectionState.waiting ||
              snapshot.connectionState == ConnectionState.none) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data == null) {
            return const Center(child: Text('الحصالة غير موجودة'));
          }
          final jar = snapshot.data!;
          return StreamBuilder<List<SavingsContribution>>(
              stream: entries,
              builder: (context, history) {
                if (history.hasError) {
                  return const Center(child: Text('تعذر تحميل سجل المساهمات'));
                }
                if (!history.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return builder(SavingsDetailData(jar, history.data!, actor));
              });
        });
  }
}
