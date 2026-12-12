part of '../wallet_page.dart';

class _RecentWalletLists extends StatelessWidget {
  const _RecentWalletLists({required this.lists});

  final List<ExpenseListRecord> lists;
  static const _accents = [
    Color(0xFF98BDFF),
    Color(0xFFC6A6FF),
    Color(0xFF81E2DA),
  ];

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    final side = 128.0 + (scale.scale(32) - 32).clamp(0, 64);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: SectionTitle('أحدث قوائم المشتريات'),
        ),
        SizedBox(
          height: side,
          child: ListView.separated(
            key: const ValueKey('recent-wallet-lists'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: lists.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final list = lists[index];
              final tint = _accents[index % _accents.length];
              return SizedBox.square(
                key: ValueKey('wallet-recent-${list.id}'),
                dimension: side,
                child: _WalletGlass(
                  tint: tint,
                  onTap: () => Get.to(() => WalletListDetailPage(list: list)),
                  child: Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconBadge(
                              SolarIconsOutline.bag,
                              size: 38,
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? tint
                                  : AppColors.primaryDark,
                            ),
                            Icon(Icons.arrow_forward_ios_rounded,
                                size: 14,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant),
                          ],
                        ),
                        const Spacer(),
                        Text(list.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                height: 1.35)),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(formatAmount(list.total),
                              style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  height: 1.3)),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
