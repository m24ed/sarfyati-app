import 'package:flutter/material.dart';

class SavingsFormFrame extends StatelessWidget {
  const SavingsFormFrame(
      {super.key,
      required this.title,
      required this.saving,
      required this.error,
      required this.onSave,
      required this.children});
  final String title;
  final bool saving;
  final String? error;
  final VoidCallback onSave;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !saving,
      child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: AbsorbPointer(
              absorbing: saving,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 16),
                    for (final child in children) ...[
                      child,
                      const SizedBox(height: 12)
                    ],
                    if (error != null)
                      Text(error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    if (saving)
                      const Text('جارٍ التأكيد… يلزم اتصال بالإنترنت'),
                    FilledButton(
                        onPressed: onSave,
                        child: Text(saving ? 'جارٍ الحفظ' : 'تأكيد الحفظ')),
                    OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('إلغاء'))
                  ]))));
}
