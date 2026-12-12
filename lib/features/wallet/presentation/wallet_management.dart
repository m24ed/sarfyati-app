part of '../wallet_page.dart';

class WalletManagementButton extends StatelessWidget {
  const WalletManagementButton(
      {super.key, required this.repository, this.compact = false});
  final WalletRepository repository;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    void openManagement() =>
        Get.to(() => _WalletManagementPage(repository: repository));
    if (compact) {
      return Tooltip(
        message: 'إدارة المحفظة',
        child: _WalletCardButton(
          icon: Icons.settings_outlined,
          label: 'إدارة',
          onTap: openManagement,
        ),
      );
    }
    return TextButton.icon(
      icon: const Icon(Icons.settings_outlined),
      label: const Text('إدارة المحفظة'),
      onPressed: openManagement,
    );
  }
}

class _WalletManagementPage extends StatefulWidget {
  const _WalletManagementPage({required this.repository});
  final WalletRepository repository;
  @override
  State<_WalletManagementPage> createState() => _WalletManagementState();
}

class _WalletManagementState extends State<_WalletManagementPage> {
  bool archived = false;
  late var lists = widget.repository.watchWalletLists();
  Future<void> reset() async {
    if (!await confirmAction(
        title: 'تصفير رصيد المحفظة؟',
        message:
            'سيُسجّل خصم بقيمة الرصيد الحالي. يمكنك مراجعة الحركات والقوائم السابقة بعد التصفير.',
        confirmLabel: 'تصفير',
        danger: true)) {
      return;
    }
    try {
      await widget.repository.resetWalletBalance();
      showSuccess('تم تصفير رصيد المحفظة');
    } catch (error) {
      showFailure(error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('إدارة المحفظة')),
        body: SafeArea(
            child: Column(children: [
          ListTile(
              leading: const Icon(Icons.account_balance_wallet_outlined),
              title: const Text('تصفير رصيد المحفظة'),
              onTap: reset),
          SwitchListTile(
              title: const Text('عرض القوائم المؤرشفة'),
              value: archived,
              onChanged: (value) => setState(() {
                    archived = value;
                    lists = widget.repository.watchWalletLists(archived: value);
                  })),
          Expanded(
              child: StreamBuilder<List<ExpenseListRecord>>(
                  stream: lists,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Center(child: Text('تعذر تحميل القوائم'));
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final items = snapshot.requireData;
                    if (items.isEmpty) {
                      return Center(
                          child: Text(archived
                              ? 'لا توجد قوائم مؤرشفة'
                              : 'لا توجد قوائم مشتريات'));
                    }
                    return ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, i) => ListTile(
                              title: Text(items[i].name),
                              subtitle: Text(formatAmount(items[i].total)),
                              trailing: IconButton(
                                  tooltip: archived
                                      ? 'استعادة القائمة'
                                      : 'أرشفة القائمة',
                                  icon: Icon(archived
                                      ? Icons.unarchive_outlined
                                      : Icons.archive_outlined),
                                  onPressed: () async {
                                    try {
                                      await widget.repository
                                          .setWalletListArchived(
                                              items[i].id, !archived);
                                    } catch (error) {
                                      showFailure(error);
                                    }
                                  }),
                            ));
                  })),
        ])),
      );
}
