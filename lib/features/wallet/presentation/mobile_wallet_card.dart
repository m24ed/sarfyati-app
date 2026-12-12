part of '../wallet_page.dart';

class _MobileWalletCard extends StatefulWidget {
  const _MobileWalletCard({
    required this.account,
    required this.accounts,
    required this.onAccountSelected,
    required this.showBack,
    required this.repository,
    required this.balance,
    required this.expensesTotal,
    required this.onReport,
  });
  final bool showBack;
  final FinancialAccount? account;
  final List<FinancialAccount> accounts;
  final ValueChanged<FinancialAccount>? onAccountSelected;
  final WalletRepository repository;
  final double? balance, expensesTotal;
  final VoidCallback? onReport;

  @override
  State<_MobileWalletCard> createState() => _MobileWalletCardState();
}

class _MobileWalletCardState extends State<_MobileWalletCard> {
  bool _showBalance = true;
  Stream<List<TreasuryRecord>>? _treasuries;

  void _watchAccount() {
    final account = widget.account;
    _treasuries = account == null
        ? null
        : widget.repository
            .watchTreasuries(account.id, ownerUid: widget.repository.uid);
  }

  @override
  void initState() {
    super.initState();
    _watchAccount();
  }

  @override
  void didUpdateWidget(_MobileWalletCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account?.id != widget.account?.id) {
      _watchAccount();
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = widget.account;
    final walletIcon = Container(
        width: 31,
        height: 31,
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .15),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: Colors.white.withValues(alpha: .20))),
        child: const Icon(SolarIconsOutline.wallet,
            color: Colors.white, size: 18));
    return _WalletPocketFrame(
      key: const ValueKey('mobile-wallet-pocket'),
      compact: true,
      header: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 10, 0),
        child: Align(
            alignment: AlignmentDirectional.topStart,
            child: Row(children: [
              if (widget.showBack) const BackButton(color: Colors.white),
              if (account != null &&
                  widget.accounts.isNotEmpty &&
                  widget.onAccountSelected != null)
                PopupMenuButton<FinancialAccount>(
                    key: const ValueKey('wallet-active-account'),
                    tooltip: 'تغيير الحساب المالي النشط',
                    onSelected: widget.onAccountSelected,
                    itemBuilder: (_) => [
                          for (final item in widget.accounts)
                            CheckedPopupMenuItem(
                                value: item,
                                checked: item.id == account.id,
                                child: Text(item.name))
                        ],
                    child: walletIcon)
              else
                walletIcon,
              const SizedBox(width: 8),
              const Expanded(
                  child: Text('المحفظة الشخصية',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800))),
              IconButton(
                tooltip: _showBalance ? 'إخفاء الرصيد' : 'إظهار الرصيد',
                color: Colors.white70,
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _showBalance = !_showBalance),
                icon: Icon(_showBalance
                    ? SolarIconsOutline.eye
                    : SolarIconsOutline.eyeClosed),
              ),
            ])),
      ),
      body: Padding(
          padding: const EdgeInsets.fromLTRB(12, 33, 12, 5),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _WalletPocketAmounts(
                    balance: widget.balance,
                    expensesTotal: widget.expensesTotal,
                    showBalance: _showBalance,
                    compact: true),
                const SizedBox(height: 3),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                      child: _WalletCardButton(
                          label: 'إيداع',
                          icon: SolarIconsOutline.cardReceive,
                          onTap: () => showWalletDepositDialog(
                              context, widget.repository))),
                  Expanded(
                      child: StreamBuilder<List<TreasuryRecord>>(
                    key: ValueKey(account?.id),
                    stream: _treasuries,
                    builder: (context, snapshot) {
                      final treasury = snapshot.data?.firstOrNull;
                      final enabled = account != null && treasury != null;
                      return Tooltip(
                        message: enabled
                            ? 'ترحيل إلى صندوق ${account.name}'
                            : account == null
                                ? 'يتاح بعد إنشاء حساب مالي'
                                : snapshot.hasError
                                    ? 'تعذر تحميل الصندوق'
                                    : 'بانتظار صندوقك في ${account.name}',
                        child: Opacity(
                            opacity: enabled ? 1 : .5,
                            child: _WalletCardButton(
                                label: 'ترحيل',
                                icon: SolarIconsOutline.transferHorizontal,
                                onTap: enabled
                                    ? () => _transferToTreasury(context,
                                        widget.repository, account, treasury)
                                    : null)),
                      );
                    },
                  )),
                  Expanded(
                      child: _WalletCardButton(
                          highlighted: true,
                          label: 'المشتريات',
                          icon: SolarIconsOutline.cart,
                          onTap: () =>
                              Get.to(() => const _MobileWalletPurchases()))),
                  Expanded(
                      child: _WalletCardButton(
                          label: 'تقرير',
                          icon: SolarIconsOutline.documentText,
                          onTap: widget.onReport)),
                  Expanded(
                    child: WalletManagementButton(
                        repository: widget.repository, compact: true),
                  ),
                ]),
              ])),
    );
  }
}
