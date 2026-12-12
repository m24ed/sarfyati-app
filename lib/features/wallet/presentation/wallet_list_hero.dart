part of '../wallet_page.dart';

class _WalletListHero extends StatelessWidget {
  const _WalletListHero({required this.name, required this.total});
  final String name;
  final double total;

  @override
  Widget build(BuildContext context) => FinancialDetailSummary(
      title: name, label: 'مجموع مشتريات القائمة', amount: formatAmount(total));
}
