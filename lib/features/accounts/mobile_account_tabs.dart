import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class MobileAccountTabs extends StatelessWidget {
  const MobileAccountTabs({super.key, required this.labels, this.controller});
  final List<String> labels;
  final TabController? controller;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white24),
                  gradient: const LinearGradient(
                      colors: [Color(0x344F6198), Color(0x226C81AE)])),
              child: TabBar(
                  controller: controller,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white70,
                  indicator: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: .8),
                      borderRadius: BorderRadius.circular(20)),
                  tabs: [
                    for (final label in labels) Tab(height: 36, text: label)
                  ]),
            )),
      );
}
