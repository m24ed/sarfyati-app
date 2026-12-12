import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import '../../core/widgets/desktop_detail_workspace.dart';
import 'application/wallet_commands.dart';
import 'domain/wallet_expense_draft.dart';
import '../../core/widgets/move_expense_sheet.dart';
import '../../core/controllers/session_controller.dart';
import '../../core/widgets/list_card_content.dart';
import '../../core/widgets/financial_detail.dart';
import '../../core/widgets/calculator_sheet.dart';
import 'package:flutter/material.dart';
import '../../core/models/list_receipt.dart';
import '../../core/widgets/list_receipts_section.dart';
import 'package:get/get.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../core/models/domain_models.dart';
import '../../core/services/pdf_export_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';

import '../../core/widgets/pdf_preview_page.dart';
import '../../core/widgets/ui_kit.dart';
import 'domain/wallet_repository.dart';
import '../treasury/received_advance_dialog.dart';

part 'presentation/wallet_summary.dart';
part 'presentation/mobile_wallet_overview.dart';
part 'presentation/mobile_wallet_card.dart';
part 'presentation/mobile_wallet_glass.dart';
part 'presentation/recent_wallet_lists.dart';
part 'presentation/wallet_lists.dart';
part 'presentation/wallet_management.dart';
part 'presentation/wallet_transactions.dart';
part 'presentation/wallet_list_detail.dart';
part 'forms/wallet_expense_sheet.dart';
part 'presentation/wallet_list_hero.dart';
part 'presentation/wallet_balance_card.dart';
part 'presentation/wallet_quick_features.dart';
part 'presentation/wallet_action_tile.dart';
part 'forms/wallet_entry_actions.dart';

enum WalletTab { overview, purchases, history }

/// Resolves the destination from live accounts, including newly created ones.
class HomeWalletPage extends StatelessWidget {
  const HomeWalletPage({super.key, this.initialTab = WalletTab.overview});

  final WalletTab initialTab;

  @override
  Widget build(BuildContext context) {
    final session = Get.find<SessionController>();
    final repository = Get.find<WalletRepository>();
    return Obx(() {
      final profile = session.profile.value;
      final selectedId = session.activeAccountId;
      if (profile == null) {
        return WalletPage(
            account: null, embedded: true, initialTab: initialTab);
      }
      return StreamBuilder<List<FinancialAccount>>(
        stream: repository.watchAccounts(profile),
        builder: (context, snapshot) {
          final accounts = (snapshot.data ?? const <FinancialAccount>[])
              .where((account) => !account.archived)
              .toList();
          final account = accounts.firstWhereOrNull(
                (account) => account.id == selectedId,
              ) ??
              accounts.firstOrNull;
          return WalletPage(
              account: account,
              embedded: true,
              initialTab: initialTab,
              accounts: accounts,
              onAccountSelected: session.chooseAccount);
        },
      );
    });
  }
}

class WalletPage extends StatelessWidget {
  const WalletPage(
      {super.key,
      required this.account,
      this.embedded = false,
      this.accounts = const [],
      this.initialTab = WalletTab.overview,
      this.onAccountSelected});
  final FinancialAccount? account;
  final bool embedded;
  final WalletTab initialTab;
  final List<FinancialAccount> accounts;
  final ValueChanged<FinancialAccount>? onAccountSelected;

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<WalletRepository>();
    if (!isDesktopDashboard &&
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      return _MobileWalletOverview(
        embedded: embedded,
        account: account,
        accounts: accounts,
        onAccountSelected: onAccountSelected,
        onReport: (balance, lists) =>
            _previewWalletPdf(repository, balance, lists),
        repository: repository,
      );
    }
    return DefaultTabController(
      length: WalletTab.values.length,
      initialIndex: initialTab.index,
      child: Scaffold(
        appBar: isDesktopDashboard
            ? null
            : AppBar(
                automaticallyImplyLeading: !embedded,
                title: const Text('المحفظة'),
              ),
        body: StreamBuilder<double>(
          stream: repository.watchWalletBalance(),
          builder: (context, walletSnapshot) =>
              StreamBuilder<List<ExpenseListRecord>>(
            stream: repository.watchWalletLists(),
            builder: (context, listsSnapshot) {
              final lists = listsSnapshot.data ?? const <ExpenseListRecord>[];
              final expensesTotal = lists.fold<double>(
                0,
                (sum, list) => sum + list.total,
              );
              final pages = <Widget>[
                _WalletManagement(
                    key: ValueKey(account?.id),
                    account: account,
                    accounts: accounts,
                    onAccountSelected: onAccountSelected),
                const _WalletListsTab(),
                const _WalletHistoryTab(),
              ];
              if (isDesktopDashboard) {
                return DesktopDetailWorkspace(
                    section: 'المحفظة الشخصية',
                    title: 'إدارة المحفظة والتحويلات',
                    labels: const ['نظرة عامة', 'المشتريات', 'الحركات'],
                    pages: pages,
                    summary: WalletBalanceCard(
                        balance: walletSnapshot.data ?? 0,
                        expensesTotal: expensesTotal,
                        onPreviewPdf: () => _previewWalletPdf(
                            repository, walletSnapshot.data ?? 0, lists),
                        onOpenExpenses: () => DefaultTabController.of(context)
                            .animateTo(WalletTab.purchases.index)));
              }
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: WalletBalanceCard(
                      balance: walletSnapshot.data ?? 0,
                      expensesTotal: expensesTotal,
                      onOpenExpenses: () => DefaultTabController.of(context)
                          .animateTo(WalletTab.purchases.index),
                      onPreviewPdf: () => _previewWalletPdf(
                        repository,
                        walletSnapshot.data ?? 0,
                        lists,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: AppSegmentedTabBar(
                      labels: ['نظرة عامة', 'المشتريات', 'الحركات'],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Padding(
                        padding: EdgeInsets.only(
                            bottom: embedded &&
                                    MediaQuery.sizeOf(context).width < 900
                                ? 100 + MediaQuery.viewPaddingOf(context).bottom
                                : 0),
                        child: TabBarView(
                          children: [
                            ...pages,
                          ],
                        )),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _previewWalletPdf(
    WalletRepository repository,
    double balance,
    List<ExpenseListRecord> lists,
  ) async {
    try {
      final expenses = await Future.wait(
        lists.map((list) => repository.watchWalletExpenses(list.id).first),
      );
      final listReceipts = await Future.wait(
        lists.map((list) async {
          final scope = ReceiptScope.wallet(listId: list.id);
          final saved =
              await repository.watchReceipts(scope, isAccountOwner: true).first;
          return Future.wait(saved.map((receipt) async => PdfReceiptImage(
                name: receipt.name,
                bytes: await repository.readReceipt(scope, receipt),
              )));
        }),
      );
      const walletScope = ReceiptScope.walletRoot();
      final savedWalletReceipts = await repository
          .watchReceipts(walletScope, isAccountOwner: true)
          .first;
      final walletReceipts = await Future.wait(
        savedWalletReceipts.map((receipt) async => PdfReceiptImage(
              name: receipt.name,
              bytes: await repository.readReceipt(walletScope, receipt),
            )),
      );
      final sections = <WalletExpensePdfSection>[
        for (var index = 0; index < lists.length; index++)
          WalletExpensePdfSection(
            list: lists[index],
            expenses: expenses[index],
            receipts: listReceipts[index],
          ),
      ];
      final bytes = await PdfExportService.buildWalletExpenseReport(
        availableBalance: balance,
        sections: sections,
        generatedAt: DateTime.now(),
        receipts: walletReceipts,
      );
      Get.to(
        () => AppPdfPreviewPage(
          title: 'صرفيات المحفظة',
          bytes: bytes,
          filename: 'wallet-expenses.pdf',
        ),
      );
    } catch (error) {
      showFailure(error);
    }
  }
}
