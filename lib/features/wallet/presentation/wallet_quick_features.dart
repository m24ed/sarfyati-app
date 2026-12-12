part of '../wallet_page.dart';

class WalletQuickFeatures extends StatelessWidget {
  const WalletQuickFeatures({
    super.key,
    required this.onPlanning,
    required this.onCommitments,
  });
  final VoidCallback onPlanning;
  final VoidCallback onCommitments;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 82,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          scrollDirection: Axis.horizontal,
          children: [
            _WalletMiniFeature(
              title: 'الميزانية',
              subtitle: 'المخطط والفعلي',
              outline: SolarIconsOutline.chartSquare,
              color: AppColors.primary,
              onTap: onPlanning,
            ),
            const SizedBox(width: 9),
            _WalletMiniFeature(
              title: 'الديون والأقساط',
              subtitle: 'الاستحقاقات',
              outline: SolarIconsOutline.billList,
              color: AppColors.primary,
              onTap: onCommitments,
            ),
            const SizedBox(width: 9),
            _WalletMiniFeature(
              title: 'الدوريات',
              subtitle: 'دخل ومصروف',
              outline: SolarIconsOutline.repeat,
              color: AppColors.primary,
              onTap: onPlanning,
            ),
          ],
        ),
      );
}

class _WalletMiniFeature extends StatelessWidget {
  const _WalletMiniFeature({
    required this.title,
    required this.subtitle,
    required this.outline,
    required this.color,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final IconData outline;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SoftCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: SizedBox(
          width: 122,
          child: Row(children: [
            Container(
              width: 37,
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .11),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                outline,
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 8.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      )),
                ],
              ),
            ),
          ]),
        ),
      );
}
