part of '../wallet_page.dart';

class _WalletAction extends StatelessWidget {
  const _WalletAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) => ListTile(
        enabled: enabled,
        contentPadding: EdgeInsets.zero,
        leading: IconBadge(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(SolarIconsOutline.altArrowLeft),
        onTap: enabled ? onTap : null,
      );
}
