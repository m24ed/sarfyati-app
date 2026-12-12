part of '../wallet_page.dart';

class _WalletListsTab extends StatelessWidget {
  const _WalletListsTab();

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<WalletRepository>();
    return StreamBuilder<List<ExpenseListRecord>>(
      stream: repository.watchWalletLists(),
      builder: (context, snapshot) {
        final lists = snapshot.data ?? const <ExpenseListRecord>[];
        return Stack(
          fit: StackFit.expand,
          children: [
            if (snapshot.hasError)
              const EmptyState(
                icon: SolarIconsOutline.cloudCross,
                title: 'تعذر تحميل قوائم المحفظة',
                message: 'تعذر تحميل البيانات. تحقق من اتصالك ثم أعد المحاولة.',
              )
            else if (!snapshot.hasData)
              const Center(child: CircularProgressIndicator())
            else if (lists.isEmpty)
              const EmptyState(
                icon: SolarIconsOutline.cart,
                title: 'لا توجد قوائم مشتريات',
                message: 'أنشئ قائمة خاصة بالمحفظة ثم أضف مشترياتك إليها.',
              )
            else
              ReorderableListView.builder(
                buildDefaultDragHandles: false,
                onReorderItem: (oldIndex, newIndex) async {
                  final reordered = [...lists];
                  reordered.insert(newIndex, reordered.removeAt(oldIndex));
                  try {
                    await repository.reorderWalletLists(
                        orderedIds: reordered.map((item) => item.id).toList());
                  } catch (error) {
                    showFailure(error);
                  }
                },
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                itemCount: lists.length,
                itemBuilder: (context, index) {
                  final list = lists[index];
                  return Padding(
                      key: ValueKey(list.id),
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SoftCard(
                        radius: 32,
                        onTap: () =>
                            Get.to(() => WalletListDetailPage(list: list)),
                        child: ListCardContent(
                          title: list.name,
                          date: formatDate(list.createdAt),
                          leading: const IconBadge(SolarIconsOutline.bag),
                          amount: Text(formatAmount(list.total),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 18)),
                          actions: [
                            ReorderableDragStartListener(
                              index: index,
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(Icons.drag_handle_rounded),
                              ),
                            ),
                            PopupMenuButton<String>(
                              icon: const Icon(SolarIconsOutline.menuDots),
                              onSelected: (value) async {
                                if (value == 'archive') {
                                  try {
                                    await repository.setWalletListArchived(
                                        list.id, true);
                                  } catch (error) {
                                    showFailure(error);
                                  }
                                } else if (value == 'edit') {
                                  _editList(context, repository, list);
                                } else if (value == 'delete') {
                                  _deleteList(repository, list);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                    value: 'archive',
                                    child: Text('أرشفة القائمة')),
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('تعديل اسم القائمة'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('حذف القائمة'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ));
                },
              ),
            PositionedDirectional(
              start: 20,
              end: 20,
              bottom: 20,
              child: AppBottomActionButton(
                onPressed: () =>
                    showCreateWalletListDialog(context, repository),
                icon: SolarIconsOutline.addCircle,
                label: 'إنشاء قائمة مشتريات',
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _editList(
    BuildContext context,
    WalletRepository repository,
    ExpenseListRecord list,
  ) async {
    final name = await _showWalletListNameSheet(
      context,
      title: 'تعديل قائمة المشتريات',
      submitLabel: 'حفظ التعديل',
      initialName: list.name,
    );
    if (name == null || name == list.name) return;
    try {
      await repository.updateWalletListName(listId: list.id, name: name);
      showSuccess('تم تعديل اسم القائمة');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _deleteList(
    WalletRepository repository,
    ExpenseListRecord list,
  ) async {
    final confirmed = await confirmAction(
      title: 'حذف قائمة المشتريات؟',
      message: 'سيتم حذف القائمة ومشترياتها وإعادة مجموعها إلى رصيد المحفظة.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await repository.deleteWalletList(list);
      showSuccess('تم حذف القائمة وإعادة مبلغها إلى المحفظة');
    } catch (error) {
      showFailure(error);
    }
  }
}

Future<void> showCreateWalletListDialog(
  BuildContext context,
  WalletRepository repository,
) async {
  final name = await _showWalletListNameSheet(
    context,
    title: 'قائمة مشتريات جديدة',
    submitLabel: 'إنشاء',
  );
  if (name == null || !context.mounted) return;
  try {
    await repository.createWalletList(name);
    showSuccess('تم إنشاء قائمة المشتريات');
  } catch (error) {
    showFailure(error);
  }
}

Future<String?> _showWalletListNameSheet(
  BuildContext context, {
  required String title,
  required String submitLabel,
  String initialName = '',
}) async {
  final controller = TextEditingController(text: initialName);
  final accepted = await showAppBottomSheet<bool>(
    context: context,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(sheetContext).textTheme.titleLarge),
          const SizedBox(height: 16),
          TextField(
            controller: controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(labelText: 'اسم القائمة'),
            onSubmitted: (_) => Navigator.of(sheetContext).pop(true),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.of(sheetContext).pop(true),
              child: Text(submitLabel),
            ),
          ),
        ],
      ),
    ),
  );
  final name = controller.text.trim();
  controller.dispose();
  return accepted == true && name.isNotEmpty ? name : null;
}
