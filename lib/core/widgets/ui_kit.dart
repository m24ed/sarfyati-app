import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../theme/app_theme.dart';
import 'desktop_detail_workspace.dart';
import 'desktop_form_dialog.dart';

final appScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.child,
    this.safeTop = true,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 112),
  });

  final Widget child;
  final bool safeTop;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: safeTop,
        child: SingleChildScrollView(
          padding: padding,
          child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: AppMetrics.contentWidth),
                  child: child)),
        ),
      );
}

class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.gradient,
    this.onTap,
    this.radius = AppMetrics.cardRadius,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: color ?? Theme.of(context).colorScheme.surface,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: dark
                ? Colors.black.withValues(alpha: .10)
                : AppColors.navy.withValues(alpha: .02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!)),
        ],
      );
}

class AppSegmentedTabBar extends StatelessWidget {
  const AppSegmentedTabBar({
    super.key,
    required this.labels,
    this.controller,
    this.isScrollable = false,
  });

  final List<String> labels;
  final TabController? controller;
  final bool isScrollable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      height: 54,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppMetrics.controlRadius),
        border: Border.all(
          color: dark ? Colors.white10 : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: dark
                ? Colors.black.withValues(alpha: .10)
                : AppColors.navy.withValues(alpha: .02),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TabBar(
        controller: controller,
        isScrollable: isScrollable,
        tabAlignment: isScrollable ? TabAlignment.start : TabAlignment.fill,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.white,
        unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
        labelStyle: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w500,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 5),
        splashBorderRadius: BorderRadius.circular(AppMetrics.controlRadius),
        overlayColor:
            WidgetStatePropertyAll(AppColors.primary.withValues(alpha: .08)),
        indicator: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(AppMetrics.controlRadius),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: .08),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        tabs: labels
            .map(
              (label) => Tab(
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class AppBottomActionButton extends StatelessWidget {
  const AppBottomActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 54,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label),
        ),
      );
}

class IconBadge extends StatelessWidget {
  const IconBadge(this.icon,
      {super.key, this.color = AppColors.primary, this.size = 48});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(size * .27),
        ),
        child:
            Icon(icon, color: AppColors.foreground(context, color), size: 24),
      );
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.radius = 36,
    this.borderColor = Colors.white,
    this.borderWidth = 2,
  });

  final String name;
  final String? photoUrl;
  final double radius;
  final Color borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: AppColors.primary.withValues(alpha: .12),
      alignment: Alignment.center,
      child: Text(
        name.isEmpty ? 'ص' : name.characters.first,
        style: TextStyle(
          color: AppColors.primary,
          fontSize: radius * .72,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .08),
            blurRadius: 10,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: photoUrl?.isNotEmpty == true
          ? Image.network(
              photoUrl!,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : fallback,
              errorBuilder: (_, __, ___) => fallback,
            )
          : fallback,
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconBadge(icon, size: 68),
            const SizedBox(height: 18),
            Text(title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 20),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ));
}

Future<bool> confirmAction({
  required String title,
  required String message,
  String confirmLabel = 'تأكيد',
  bool danger = false,
}) async {
  final context = Get.context;
  if (context == null) return false;
  final result = await showAppBottomSheet<bool>(
    context: context,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(sheetContext).textTheme.titleLarge),
          const SizedBox(height: 10),
          Text(
            message,
            style: TextStyle(
              color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(false),
                  child: const Text('إلغاء'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: danger
                      ? FilledButton.styleFrom(
                          backgroundColor: AppColors.danger,
                        )
                      : null,
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                  child: Text(confirmLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return result == true;
}

Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
}) async {
  if (isDesktopDashboard) {
    return showDesktopFormDialog<T>(context, builder,
        dismissible: isDismissible);
  }
  final result = await showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 5,
            margin: const EdgeInsets.only(top: 10, bottom: 14),
            decoration: BoxDecoration(
              color: Theme.of(sheetContext)
                  .colorScheme
                  .outlineVariant
                  .withValues(alpha: .9),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Flexible(child: builder(sheetContext)),
        ],
      ),
    ),
  );
  // Route.popped completes before the reverse animation has fully disposed
  // MediaQuery/Theme dependents. Let that teardown finish before callers
  // mutate Firestore-backed parents and trigger a page rebuild.
  await Future<void>.delayed(const Duration(milliseconds: 250));
  return result;
}

Future<DateTime?> showAppDatePickerBottomSheet({
  required BuildContext context,
  required DateTime initialDate,
}) {
  var selected = initialDate;
  return showAppBottomSheet<DateTime>(
    context: context,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setState) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('اختيار التاريخ',
                style: Theme.of(context).textTheme.titleLarge),
            CalendarDatePicker(
              initialDate: selected,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
              onDateChanged: (value) => setState(() => selected = value),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(selected),
                child: const Text('اعتماد التاريخ'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void showSuccess(String message) => _showMessage(
      title: 'تم بنجاح',
      message: message,
      color: AppColors.secondary,
      icon: SolarIconsOutline.checkCircle,
    );

void showFailure(Object error) {
  final raw = error.toString().replaceFirst('Exception: ', '');
  _showMessage(
    title: 'تعذر إكمال العملية',
    message: raw,
    color: AppColors.danger,
    icon: SolarIconsOutline.dangerCircle,
  );
}

void _showMessage({
  required String title,
  required String message,
  required Color color,
  required IconData icon,
}) {
  void display() {
    final messenger = appScaffoldMessengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          backgroundColor: AppColors.navy,
          content: Row(
            children: [
              Icon(icon,
                  color: color == AppColors.danger
                      ? AppColors.dangerLight
                      : AppColors.successLight),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(message, style: const TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
  }

  if (appScaffoldMessengerKey.currentState != null) {
    display();
  } else {
    WidgetsBinding.instance.addPostFrameCallback((_) => display());
  }
}
