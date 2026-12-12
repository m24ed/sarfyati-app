import 'package:flutter/material.dart';
import '../models/domain_models.dart';
import '../utils/formatters.dart';
import 'ui_kit.dart';
import '../../features/wallet/domain/wallet_repository.dart';

Future<void> showMoveExpenseSheet({
  required BuildContext context,
  required WalletRepository repository,
  required ExpenseRecord expense,
  required ExpenseListRecord source,
  required Stream<List<ExpenseListRecord>> destinations,
  String? accountId,
}) async {
  final selected = await showAppBottomSheet<ExpenseListRecord>(
    context: context,
    builder: (_) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('نقل إلى قائمة أخرى',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Text('${expense.itemName} • ${formatAmount(expense.total)}'),
        const SizedBox(height: 8),
        const Text(
            'ينتقل السعر والعدد والتاريخ دون خصم جديد. فواتير القائمة تبقى في مكانها.'),
        const SizedBox(height: 12),
        SizedBox(
            height: 280,
            child: StreamBuilder<List<ExpenseListRecord>>(
              stream: destinations,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                      child: Text('تعذر تحميل القوائم؛ أعد المحاولة'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final lists = snapshot.data!
                    .where((list) =>
                        list.id != source.id && list.kind == source.kind)
                    .toList();
                if (lists.isEmpty) {
                  return const Center(
                      child: Text(
                          'لا توجد قائمة أخرى من النوع نفسه. أنشئ قائمة ثم أعد المحاولة.'));
                }
                return ListView.builder(
                    itemCount: lists.length,
                    itemBuilder: (context, index) => ListTile(
                          title: Text(lists[index].name),
                          subtitle: const Text(
                              'نقل إلى المصاريف المباشرة لهذه القائمة'),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: () => Navigator.pop(context, lists[index]),
                        ));
              },
            )),
      ]),
    ),
  );
  if (selected == null) return;
  try {
    await repository.moveExpense(
        accountId: accountId,
        expenseId: expense.id,
        sourceListId: source.id,
        destinationListId: selected.id);
    showSuccess('تم نقل العملية إلى ${selected.name}');
  } catch (error) {
    showFailure(error);
  }
}
