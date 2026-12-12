import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_identity.dart';
import 'dashboard_style.dart';

class DesktopToolbar extends StatelessWidget {
  const DesktopToolbar({
    super.key,
    required this.userName,
    required this.onProfile,
    required this.onSearch,
  });

  final String userName;
  final VoidCallback onProfile, onSearch;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final compact = box.maxWidth < 640;
      final avatar = CircleAvatar(
        radius: 16,
        backgroundColor: AppColors.darkPrimaryTint,
        child: Text(userName.trim().characters.firstOrNull ?? 'ص',
            style: const TextStyle(
                color: AppColors.primaryLight, fontWeight: FontWeight.w600)),
      );
      return Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [AppColors.brandBlue, AppColors.primaryDark]),
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(Icons.account_balance_wallet_outlined,
              color: Colors.white, size: 21),
        ),
        const SizedBox(width: 9),
        const Text(desktopAppName,
            textDirection: TextDirection.ltr,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const Spacer(),
        if (compact)
          IconButton(
              tooltip: 'بحث في العمليات',
              onPressed: onSearch,
              icon: const Icon(Icons.search_rounded))
        else
          SizedBox(
            width: box.maxWidth >= 900 ? 260 : 180,
            child: OutlinedButton(
              onPressed: onSearch,
              style: OutlinedButton.styleFrom(
                backgroundColor: DeskColors.rail,
                side: const BorderSide(color: DeskColors.line),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: const Size(0, 42),
              ),
              child: const Row(children: [
                Icon(Icons.search_rounded, size: 19),
                SizedBox(width: 8),
                Expanded(
                  child: Text('بحث في العمليات',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: DeskColors.muted)),
                ),
              ]),
            ),
          ),
        SizedBox(width: compact ? 4 : 16),
        if (compact)
          IconButton(tooltip: 'حسابي', onPressed: onProfile, icon: avatar)
        else
          TextButton(
            onPressed: onProfile,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              avatar,
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 125),
                child: Text(userName,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ]),
          ),
      ]);
    });
  }
}
