part of '../wallet_page.dart';

class _MobileWalletOverview extends StatefulWidget {
  const _MobileWalletOverview(
      {required this.embedded,
      required this.account,
      required this.accounts,
      required this.onAccountSelected,
      required this.onReport,
      required this.repository});
  final bool embedded;
  final FinancialAccount? account;
  final List<FinancialAccount> accounts;
  final ValueChanged<FinancialAccount>? onAccountSelected;
  final void Function(double, List<ExpenseListRecord>) onReport;
  final WalletRepository repository;

  @override
  State<_MobileWalletOverview> createState() => _MobileWalletOverviewState();
}

class _MobileWalletOverviewState extends State<_MobileWalletOverview> {
  late final _balance = widget.repository.watchWalletBalance();
  late final _lists = widget.repository.watchWalletLists();
  late final _history = widget.repository.watchWalletTransactions();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: _WalletBackdrop(
            child: SafeArea(
          child: StreamBuilder<List<ExpenseListRecord>>(
            stream: _lists,
            builder: (context, listsSnapshot) {
              final lists = listsSnapshot.data ?? const <ExpenseListRecord>[];
              final card = StreamBuilder<double>(
                stream: _balance,
                builder: (context, balance) => _MobileWalletCard(
                  account: widget.account,
                  accounts: widget.accounts,
                  onAccountSelected: widget.onAccountSelected,
                  showBack: !widget.embedded && Navigator.canPop(context),
                  repository: widget.repository,
                  balance: balance.data,
                  expensesTotal: listsSnapshot.hasData
                      ? lists.fold<double>(0, (sum, list) => sum + list.total)
                      : null,
                  onReport: balance.hasData && listsSnapshot.hasData
                      ? () => widget.onReport(balance.data!, lists)
                      : null,
                ),
              );
              return Column(children: [
                Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: card),
                Expanded(
                    child: StreamBuilder<List<WalletTransactionRecord>>(
                  stream: _history,
                  builder: (context, history) {
                    final entries =
                        history.data ?? const <WalletTransactionRecord>[];
                    final byId = {for (final list in lists) list.id: list};
                    final seen = <String>{};
                    final recent = entries
                        .where((entry) => entry.isExpense)
                        .map((entry) => byId[entry.listId])
                        .nonNulls
                        .where((list) => seen.add(list.id))
                        .toList();
                    return CustomScrollView(
                      slivers: [
                        if (listsSnapshot.hasError)
                          const SliverToBoxAdapter(
                              child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('تعذر تحميل قوائم المحفظة'),
                          ))
                        else if (recent.isNotEmpty)
                          SliverToBoxAdapter(
                              child: _RecentWalletLists(lists: recent)),
                        const SliverToBoxAdapter(
                            child: Padding(
                          padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
                          child: SectionTitle('الحركات'),
                        )),
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                              16,
                              0,
                              16,
                              widget.embedded &&
                                      MediaQuery.sizeOf(context).width < 900
                                  ? 108
                                  : 20),
                          sliver: history.hasError
                              ? const SliverToBoxAdapter(
                                  child: Text('تعذر تحميل سجل الحركات'))
                              : !history.hasData
                                  ? const SliverToBoxAdapter(
                                      child: Center(
                                          child: CircularProgressIndicator()))
                                  : entries.isEmpty
                                      ? const SliverToBoxAdapter(
                                          child: EmptyState(
                                          icon: SolarIconsOutline.billList,
                                          title: 'لا توجد حركات مسجلة',
                                          message:
                                              'ستظهر هنا الإيداعات والترحيلات والمشتريات.',
                                        ))
                                      : SliverList.separated(
                                          itemCount: entries.length,
                                          separatorBuilder: (_, __) =>
                                              const SizedBox(height: 8),
                                          itemBuilder: (_, index) =>
                                              _WalletHistoryEntry(
                                                  glass: true,
                                                  entry: entries[index],
                                                  repository:
                                                      widget.repository),
                                        ),
                        ),
                      ],
                    );
                  },
                ))
              ]);
            },
          ),
        )),
      );
}

class _MobileWalletPurchases extends StatelessWidget {
  const _MobileWalletPurchases();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('قوائم المشتريات'), actions: [
          TextButton.icon(
            icon: const Icon(SolarIconsOutline.billList),
            label: const Text('الفواتير'),
            onPressed: () => Get.to(() => Scaffold(
                  appBar: AppBar(title: const Text('فواتير المحفظة')),
                  body: SafeArea(
                      child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: const [
                      ListReceiptsSection(
                        scope: ReceiptScope.walletRoot(),
                        isAccountOwner: true,
                        title: 'الفواتير العامة',
                      )
                    ],
                  )),
                )),
          ),
        ]),
        body: const SafeArea(child: _WalletListsTab()),
      );
}
