import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';

class TreasuryActionDock extends StatelessWidget {
  const TreasuryActionDock(
      {super.key, required this.onAdd, required this.onTransfer});
  final VoidCallback onAdd, onTransfer;

  Future<void> _choose(BuildContext context) async {
    final choice = await showAppBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('ما العملية التي تريد إجراءها؟',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 14),
              ListTile(
                  leading: const Icon(SolarIconsOutline.addCircle),
                  title: const Text('إضافة سلفة'),
                  subtitle: const Text('تسجيل سلفة مستلمة في الصندوق'),
                  onTap: () => Navigator.pop(sheetContext, true)),
              const Divider(),
              ListTile(
                  leading: const Icon(SolarIconsOutline.transferVertical),
                  title: const Text('ترحيل'),
                  subtitle: const Text('تحويل مبلغ من الصندوق إلى المحفظة'),
                  onTap: () => Navigator.pop(sheetContext, false)),
            ]),
      ),
    );
    if (!context.mounted || choice == null) return;
    if (choice) {
      onAdd();
    } else {
      onTransfer();
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(32, 8, 32, 12),
        child: Center(
            heightFactor: 1,
            child: SizedBox(
              width: 230,
              child: FilledButton.icon(
                onPressed: () => _choose(context),
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    minimumSize: const Size(0, 50),
                    shape: const StadiumBorder()),
                icon: const Icon(SolarIconsOutline.addCircle, size: 22),
                label: const Text('عملية جديدة'),
              ),
            )),
      );
}
