import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/core/theme/app_theme.dart';
import 'package:sarfiyat_app/features/accounts/accounts_page.dart';
import 'package:sarfiyat_app/features/accounts/accounts_fund_card.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    final fontLoader = FontLoader('IBMPlexSansArabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await fontLoader.load();
    final iconLoader = FontLoader('packages/solar_icons/SolarIconsOutline')
      ..addFont(
          rootBundle.load('packages/solar_icons/fonts/SolarIconsOutline.ttf'));
    await iconLoader.load();
  });

  for (final deficit in [false, true]) {
    testWidgets('accounts page visual reference, deficit $deficit',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final accounts = [
        FinancialAccount(
          id: 'home',
          name: 'حساب المنزل',
          description: '',
          ownerUid: 'current-user',
          ownerName: 'محمد العامري',
          archived: false,
          totalExpenses: 1250000,
          createdAt: DateTime(2026, 7, 14),
        ),
        FinancialAccount(
          id: 'work',
          name: 'مصاريف العمل',
          description: '',
          ownerUid: 'another-owner',
          ownerName: 'أحمد كريم',
          archived: false,
          totalExpenses: 900000,
          createdAt: DateTime(2026, 7, 10),
        ),
      ];

      final received = deficit ? 1000000.0 : 1500000.0;
      final expenses = accounts.first.totalExpenses;
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark,
          locale: const Locale('ar', 'IQ'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              appBar: AppBar(
                  toolbarHeight: 46,
                  title: const Text('الحسابات المالية'),
                  actions: [
                    IconButton(
                        onPressed: () {},
                        icon: const Icon(SolarIconsOutline.addCircle)),
                    IconButton(
                        onPressed: () {},
                        icon: const Icon(SolarIconsOutline.archive))
                  ]),
              body: Column(children: [
                AccountsFundCard(
                    compact: true,
                    accountName: 'حساب المنزل',
                    balance: received,
                    expenses: expenses,
                    remaining: received - expenses,
                    onOpen: () {}),
                Expanded(
                    child: AccountsListContent(
                  compact: true,
                  accounts: accounts,
                  currentUserUid: 'current-user',
                  onCreate: () {},
                  onOpenAccount: (_) {},
                  onAccountAction: (_, __) {},
                )),
              ]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile(deficit
            ? 'goldens/accounts_page_deficit.png'
            : 'goldens/accounts_page.png'),
      );
    });
  }
}
