part of '../wallet_page.dart';

class _WalletManagement extends StatelessWidget {
  const _WalletManagement(
      {super.key,
      required this.account,
      required this.accounts,
      this.onAccountSelected});
  final FinancialAccount? account;
  final List<FinancialAccount> accounts;
  final ValueChanged<FinancialAccount>? onAccountSelected;

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<WalletRepository>();
    return StreamBuilder<List<TreasuryRecord>>(
      stream: account == null
          ? Stream.value(const <TreasuryRecord>[])
          : repository.watchTreasuries(
              account!.id,
              ownerUid: repository.uid,
            ),
      builder: (context, snapshot) {
        final treasuries = snapshot.data ?? const <TreasuryRecord>[];
        final treasury = treasuries.isEmpty ? null : treasuries.first;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
          children: [
            const SectionTitle('إدارة المحفظة'),
            const SizedBox(height: 12),
            if (accounts.isNotEmpty && onAccountSelected != null) ...[
              PopupMenuButton<FinancialAccount>(
                key: const ValueKey('wallet-active-account'),
                tooltip: 'تغيير الحساب المالي النشط',
                onSelected: onAccountSelected,
                itemBuilder: (_) => accounts
                    .map((item) => CheckedPopupMenuItem<FinancialAccount>(
                          value: item,
                          checked: item.id == account?.id,
                          child: Text(item.name),
                        ))
                    .toList(),
                child: ListTile(
                  title: const Text('الحساب المالي النشط • تغيير'),
                  subtitle: Text(account?.name ?? 'اختيار حساب'),
                  trailing: const Icon(SolarIconsOutline.altArrowDown),
                ),
              ),
              const SizedBox(height: 12),
            ],
            const ListReceiptsSection(
              scope: ReceiptScope.walletRoot(),
              isAccountOwner: true,
            ),
            const SizedBox(height: 16),
            SoftCard(
              child: Column(
                children: [
                  _WalletAction(
                    icon: SolarIconsOutline.cardReceive,
                    title: 'إضافة أموال إلى المحفظة',
                    subtitle: 'سجّل المصدر والمبلغ والتاريخ',
                    onTap: () => showWalletDepositDialog(context, repository),
                  ),
                  const Divider(height: 28),
                  _WalletAction(
                    icon: SolarIconsOutline.transferHorizontal,
                    title: 'ترحيل إلى الصندوق الرئيسي',
                    subtitle: account == null
                        ? 'يتاح بعد إنشاء حساب مالي'
                        : snapshot.hasError
                            ? 'تعذر تحميل الصندوق، أعد المحاولة'
                            : treasury == null
                                ? 'بانتظار صندوقك في ${account!.name}'
                                : account!.name,
                    enabled: account != null && treasury != null,
                    onTap: () => _transferToTreasury(
                      context,
                      repository,
                      account!,
                      treasury!,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SoftCard(
              child: Row(
                children: [
                  const IconBadge(SolarIconsOutline.infoCircle),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'كل إيداع أو ترحيل سيظهر في سجل الحركات. حذف مبلغ مرحّل من الصندوق يحذفه نهائياً ولا يعيده إلى الصندوق.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.outline,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
