import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/models/financial_read_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/desktop_glass.dart';
import '../domain/wallet_repository.dart';
import '../wallet_page.dart';

class DesktopWalletPurchaseLists extends StatefulWidget {
  const DesktopWalletPurchaseLists({super.key, required this.repository});

  final WalletRepository repository;

  @override
  State<DesktopWalletPurchaseLists> createState() =>
      _DesktopWalletPurchaseListsState();
}

class _DesktopWalletPurchaseListsState
    extends State<DesktopWalletPurchaseLists> {
  late Stream<List<ExpenseListRecord>> _lists =
      widget.repository.watchWalletLists();

  @override
  void didUpdateWidget(covariant DesktopWalletPurchaseLists oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) {
      _lists = widget.repository.watchWalletLists();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DesktopGlass(
      radius: 22,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Icon(Icons.shopping_bag_outlined,
                color: AppColors.primaryLight, size: 21),
            const SizedBox(width: 9),
            Expanded(
              child: Text('قوائم المشتريات',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              WalletManagementButton(repository: widget.repository),
              OutlinedButton.icon(
                icon: const Icon(Icons.add, size: 17),
                label: const Text('إنشاء قائمة مشتريات'),
                onPressed: () =>
                    showCreateWalletListDialog(context, widget.repository),
              ),
              TextButton(
                onPressed: () => Get.to(() =>
                    const HomeWalletPage(initialTab: WalletTab.purchases)),
                child: const Text('عرض كل القوائم'),
              ),
            ],
          ),
          const Divider(height: 20),
          StreamBuilder<List<ExpenseListRecord>>(
            stream: _lists,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Column(children: [
                  const Text('تعذر تحميل قوائم المحفظة'),
                  TextButton(
                    onPressed: () => setState(() {
                      _lists = widget.repository.watchWalletLists();
                    }),
                    child: const Text('إعادة المحاولة'),
                  ),
                ]);
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(14),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final lists = snapshot.data!;
              if (lists.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('لا توجد قوائم مشتريات',
                      style: TextStyle(color: AppColors.darkMuted)),
                );
              }
              return ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView.separated(
                  primary: false,
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: lists.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final list = lists[index];
                    return ListTile(
                      key: ValueKey(list.id),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      title: Text(list.name, style: theme.textTheme.titleSmall),
                      subtitle: Text(formatDate(list.createdAt),
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: AppColors.darkMuted)),
                      trailing: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 106),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(formatAmount(list.total),
                              style: theme.textTheme.labelLarge
                                  ?.copyWith(color: AppColors.primaryLight)),
                        ),
                      ),
                      onTap: () =>
                          Get.to(() => WalletListDetailPage(list: list)),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
