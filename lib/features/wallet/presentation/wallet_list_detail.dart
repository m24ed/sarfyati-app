part of '../wallet_page.dart';

class WalletListDetailPage extends StatelessWidget {
  const WalletListDetailPage({super.key, required this.list});
  final ExpenseListRecord list;

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<WalletRepository>();
    return StreamBuilder<List<ExpenseListRecord>>(
      stream: repository.watchWalletLists(),
      builder: (context, listsSnapshot) {
        final current = (listsSnapshot.data ?? const <ExpenseListRecord>[])
                .where((item) => item.id == list.id)
                .firstOrNull ??
            list;
        final purchases = StreamBuilder<List<ExpenseRecord>>(
          stream: repository.watchWalletExpenses(current.id),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const EmptyState(
                icon: SolarIconsOutline.cloudCross,
                title: 'تعذر تحميل المشتريات',
                message:
                    'تعذر الوصول إلى بيانات المحفظة. تحقق من قواعد Firestore.',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final expenses = snapshot.data!;
            if (expenses.isEmpty) {
              return const EmptyState(
                icon: SolarIconsOutline.bag,
                title: 'لا توجد مشتريات',
                message: 'أضف أول عنصر إلى هذه القائمة.',
              );
            }
            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: expenses.length,
              itemBuilder: (context, index) {
                final expense = expenses[index];
                return Padding(
                  key: ValueKey(expense.id),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SoftCard(
                    radius: 32,
                    child: ListCardContent(
                      title: expense.itemName,
                      leading: const IconBadge(SolarIconsOutline.bag),
                      date: formatDate(expense.date),
                      unitDetails:
                          '${formatEditableAmount(expense.quantity)} × ${formatAmount(expense.unitPrice)}',
                      amount: Text(formatAmount(expense.total),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 18)),
                      actions: [
                        PopupMenuButton<String>(
                          icon: const Icon(SolarIconsOutline.menuDots),
                          onSelected: (value) {
                            if (value == 'edit') {
                              _editExpense(
                                  context, repository, current, expense);
                            } else if (value == 'move') {
                              showMoveExpenseSheet(
                                  context: context,
                                  repository: repository,
                                  expense: expense,
                                  source: current,
                                  destinations: repository.watchWalletLists());
                            } else {
                              _deleteExpense(repository, current, expense);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                                value: 'edit', child: Text('تعديل المشتريات')),
                            PopupMenuItem(
                                value: 'move',
                                child: Text('نقل إلى قائمة أخرى')),
                            PopupMenuItem(value: 'delete', child: Text('حذف')),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
        if (isDesktopDashboard) {
          return DefaultTabController(
              length: 2,
              child: DesktopDetailWorkspace(
                  title: current.name,
                  section: 'مشتريات المحفظة',
                  labels: const ['مشتريات القائمة', 'الفواتير'],
                  summary:
                      _WalletListHero(name: current.name, total: current.total),
                  actions: [
                    FilledButton.icon(
                        onPressed: () => showWalletExpenseDialog(
                            context, repository, current),
                        icon: const Icon(Icons.add),
                        label: const Text('إضافة مشتريات')),
                    IconButton(
                        tooltip: 'تعديل القائمة',
                        onPressed: () =>
                            _editList(context, repository, current),
                        icon: const Icon(Icons.edit_outlined)),
                    IconButton(
                        tooltip: 'تقرير PDF',
                        onPressed: () => _previewList(repository, current),
                        icon: const Icon(Icons.picture_as_pdf_outlined))
                  ],
                  pages: [
                    ListView(
                        padding: const EdgeInsets.all(16),
                        children: [purchases]),
                    ListView(padding: const EdgeInsets.all(16), children: [
                      ListReceiptsSection(
                          scope: ReceiptScope.wallet(listId: current.id),
                          isAccountOwner: true)
                    ])
                  ]));
        }
        return FinancialDetailScaffold(
          appBar: AppBar(
            title: Text(current.name),
            actions: [
              IconButton(
                  tooltip: 'تعديل القائمة',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _editList(context, repository, current)),
              IconButton(
                  tooltip: 'تقرير PDF',
                  icon: const Icon(SolarIconsOutline.document),
                  onPressed: () => _previewList(repository, current)),
            ],
          ),
          body: Stack(
            children: [
              ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 105),
                children: [
                  _WalletListHero(name: current.name, total: current.total),
                  const SizedBox(height: 22),
                  ListReceiptsSection(
                    scope: ReceiptScope.wallet(listId: current.id),
                    isAccountOwner: true,
                  ),
                  const SizedBox(height: 22),
                  const SectionTitle('مشتريات القائمة'),
                  const SizedBox(height: 10),
                  purchases,
                ],
              ),
              PositionedDirectional(
                start: 20,
                end: 20,
                bottom: 20,
                child: AppBottomActionButton(
                  onPressed: () =>
                      showWalletExpenseDialog(context, repository, current),
                  icon: SolarIconsOutline.addCircle,
                  label: 'إضافة مشتريات',
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _editExpense(BuildContext context, WalletRepository repository,
      ExpenseListRecord currentList, ExpenseRecord expense) async {
    final draft = await showAppBottomSheet<WalletExpenseDraft>(
        context: context,
        builder: (_) => _WalletExpenseSheet(initial: expense));
    if (draft == null) return;
    try {
      await WalletCommands(repository)
          .savePurchase(currentList, draft, previous: expense);
      showSuccess('تم تعديل المشتريات وتحديث الرصيد');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _deleteExpense(
    WalletRepository repository,
    ExpenseListRecord currentList,
    ExpenseRecord expense,
  ) async {
    final confirmed = await confirmAction(
      title: 'حذف المشتريات؟',
      message: 'سيتم حذف العنصر وإعادة مبلغه إلى المحفظة.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await repository.deleteWalletExpense(
        list: currentList,
        expense: expense,
      );
      showSuccess('تم حذف العنصر وإعادة المبلغ إلى المحفظة');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _editList(
    BuildContext context,
    WalletRepository repository,
    ExpenseListRecord currentList,
  ) async {
    final name = await _showWalletListNameSheet(
      context,
      title: 'تعديل قائمة المشتريات',
      submitLabel: 'حفظ التعديل',
      initialName: currentList.name,
    );
    if (name == null || name == currentList.name) return;
    try {
      await repository.updateWalletListName(
        listId: currentList.id,
        name: name,
      );
      showSuccess('تم تعديل اسم القائمة');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _previewList(
    WalletRepository repository,
    ExpenseListRecord currentList,
  ) async {
    try {
      final expenses =
          await repository.watchWalletExpenses(currentList.id).first;
      final receiptScope = ReceiptScope.wallet(listId: currentList.id);
      final savedReceipts = await repository
          .watchReceipts(receiptScope, isAccountOwner: true)
          .first;
      final receipts = await Future.wait(
        savedReceipts.map((receipt) async => PdfReceiptImage(
              name: receipt.name,
              bytes: await repository.readReceipt(receiptScope, receipt),
            )),
      );
      final bytes = await PdfExportService.buildWalletExpenseList(
        list: currentList,
        expenses: expenses,
        generatedAt: DateTime.now(),
        receipts: receipts,
      );
      Get.to(
        () => AppPdfPreviewPage(
          title: currentList.name,
          bytes: bytes,
          filename: 'wallet-list-${currentList.id}.pdf',
        ),
      );
    } catch (error) {
      showFailure(error);
    }
  }
}
