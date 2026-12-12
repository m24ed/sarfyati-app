import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/core/services/pdf_export_service.dart';

class _FundingProbe extends ExpenseRecord {
  _FundingProbe()
      : super(
            id: 'probe',
            itemName: 'خدمة',
            unitPrice: 100,
            quantity: 1,
            total: 100,
            date: DateTime(2026),
            createdByUid: 'owner',
            settled: false,
            treasuryId: null);
  int reads = 0;
  @override
  String get fundingLabel {
    reads++;
    return super.fundingLabel;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Arabic PDF exports are generated with list details', () async {
    await initializeDateFormatting('ar');
    final account = FinancialAccount(
      id: 'account-preview',
      name: 'حساب المنزل',
      description: '',
      ownerUid: 'owner',
      ownerName: 'محمد العامري',
      archived: false,
      totalExpenses: 375000,
      createdAt: DateTime(2026, 7, 14),
    );
    final list = ExpenseListRecord(
      id: 'list-preview',
      name: 'مصاريف شهر تموز',
      kind: ListKind.regular,
      createdByUid: 'owner',
      total: 375000,
      createdAt: DateTime(2026, 7, 14),
      sortOrder: 1,
    );
    final firstOrderedList = ExpenseListRecord(
      id: 'first-ordered-list',
      name: 'القائمة المرتبة أولاً',
      kind: ListKind.regular,
      createdByUid: 'owner',
      total: 125000,
      createdAt: DateTime(2026, 7, 15),
      sortOrder: 0,
    );
    final expenses = List.generate(
      42,
      (index) => ExpenseRecord(
        id: '${index + 1}',
        itemName: index.isEven ? 'كارتون موز' : 'كارتون حليب',
        unitPrice: 25000 + (index * 500),
        quantity: (index % 4) + 1,
        total: (25000 + (index * 500)) * ((index % 4) + 1),
        date: DateTime(2026, 7, 14),
        createdAt: DateTime(2026, 7, 14, 9, index),
        createdByUid: 'owner',
        settled: false,
        treasuryId: null,
        partySide: index.isEven ? 'عليه' : 'له',
      ),
    );
    final directory = Directory('tmp/pdfs')..createSync(recursive: true);
    final probe = _FundingProbe();
    final privateList = ExpenseListRecord(
        id: 'private',
        name: 'خاص',
        kind: ListKind.private,
        createdByUid: 'owner',
        total: 100,
        createdAt: DateTime(2026));
    for (final grouped in [false, true]) {
      final bytes = await PdfExportService.buildExpenseList(
          account: account,
          list: privateList,
          expenses: [probe],
          generatedAt: DateTime(2026),
          sections: grouped
              ? [
                  ExpenseListPdfSection(title: 'فرعية', expenses: [probe])
                ]
              : []);
      expect(bytes.length, greaterThan(1000));
      expect(probe.reads, 0);
    }
    await PdfExportService.buildExpenseList(
        account: account,
        list: list,
        expenses: [probe],
        generatedAt: DateTime(2026));
    expect(probe.reads, greaterThan(0));
    final summary = await PdfExportService.buildExpenseSummary(
      account: account,
      receivedAdvancesTotal: 1000000,
      expensesTotal: 500000,
      lists: [list, firstOrderedList],
    );
    final deficitSummary = await PdfExportService.buildExpenseSummary(
      account: account,
      receivedAdvancesTotal: 400000,
      expensesTotal: 500000,
      lists: [list, firstOrderedList],
    );
    final receipt = PdfReceiptImage(
      name: 'فاتورة تجريبية',
      bytes: base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      ),
    );
    final details = await PdfExportService.buildExpenseList(
      account: account,
      list: list,
      expenses: expenses,
      generatedAt: DateTime(2026, 7, 14),
      receipts: [receipt],
      sections: [
        ExpenseListPdfSection(
          title: 'قائمة ماجد المحزوم',
          expenses: expenses.take(24).toList(),
        ),
        ExpenseListPdfSection(
          title: 'قائمة محمد عبد الحسين',
          expenses: expenses.skip(24).toList(),
        ),
      ],
    );
    final accountReport = await PdfExportService.buildAccountExpenseReport(
      account: account,
      sections: [
        AccountExpensePdfSection(list: list, expenses: expenses),
        AccountExpensePdfSection(
          list: ExpenseListRecord(
            id: 'private-list',
            name: 'مصروف خاص لا يظهر',
            kind: ListKind.private,
            createdByUid: 'owner',
            total: 999999,
            createdAt: DateTime(2026, 7, 14),
          ),
          expenses: const [],
        ),
      ],
      generatedAt: DateTime(2026, 7, 14),
    );
    final client = ClientRecord(
      id: 'client-preview',
      name: 'أحمد كريم',
      email: 'ahmed@example.com',
      uid: 'client-uid',
      isVirtual: false,
    );
    final clientOverview = ClientOverview(
      client: client,
      accounts: [
        ClientAccountSummary(
          account: account,
          client: client,
          advancesCount: 2,
          advancesTotal: 500000,
          expensesTotal: 375000,
          remainingBalance: 125000,
          listsCount: 1,
        ),
      ],
    );
    final clientReport = await PdfExportService.buildClientReport(
      overview: clientOverview,
      generatedAt: DateTime(2026, 7, 14),
    );
    final clientsReport = await PdfExportService.buildClientsReport(
      clients: [clientOverview],
      generatedAt: DateTime(2026, 7, 14),
    );
    final walletList = ExpenseListRecord(
      id: 'wallet-list-preview',
      name: 'مشتريات البيت من المحفظة',
      kind: ListKind.regular,
      createdByUid: 'owner',
      total: expenses.fold<double>(0, (sum, item) => sum + item.total),
      createdAt: DateTime(2026, 7, 14),
    );
    final walletListReport = await PdfExportService.buildWalletExpenseList(
      list: walletList,
      expenses: expenses,
      generatedAt: DateTime(2026, 7, 14),
      receipts: [receipt],
    );
    final walletReport = await PdfExportService.buildWalletExpenseReport(
      availableBalance: 1425000,
      sections: [
        WalletExpensePdfSection(list: walletList, expenses: expenses),
        WalletExpensePdfSection(
          list: ExpenseListRecord(
            id: 'wallet-list-empty',
            name: 'قائمة احتياطية',
            kind: ListKind.regular,
            createdByUid: 'owner',
            total: 0,
            createdAt: DateTime(2026, 7, 15),
          ),
          expenses: const [],
        ),
      ],
      generatedAt: DateTime(2026, 7, 14),
    );
    final outputDirectory = Directory('output/pdf')
      ..createSync(recursive: true);
    File('${directory.path}/expense-summary-preview.pdf')
        .writeAsBytesSync(summary);
    File('${directory.path}/expense-summary-deficit-preview.pdf')
        .writeAsBytesSync(deficitSummary);
    File('${directory.path}/expense-list-preview.pdf')
        .writeAsBytesSync(details);
    File('${directory.path}/account-expenses-preview.pdf')
        .writeAsBytesSync(accountReport);
    File('${directory.path}/client-preview.pdf').writeAsBytesSync(clientReport);
    File('${directory.path}/clients-preview.pdf')
        .writeAsBytesSync(clientsReport);
    File('${directory.path}/wallet-list-preview.pdf')
        .writeAsBytesSync(walletListReport);
    File('${outputDirectory.path}/wallet-expenses-preview.pdf')
        .writeAsBytesSync(walletReport);

    expect(summary.length, greaterThan(1000));
    expect(deficitSummary.length, greaterThan(1000));
    expect(details.length, greaterThan(summary.length));
    expect(accountReport.length, greaterThan(1000));
    expect(clientReport.length, greaterThan(1000));
    expect(clientsReport.length, greaterThan(1000));
    expect(walletListReport.length, greaterThan(1000));
    expect(walletReport.length, greaterThan(1000));
    expect(String.fromCharCodes(summary.take(4)), '%PDF');
    expect(String.fromCharCodes(deficitSummary.take(4)), '%PDF');
    expect(String.fromCharCodes(details.take(4)), '%PDF');
    expect(String.fromCharCodes(accountReport.take(4)), '%PDF');
    expect(String.fromCharCodes(clientReport.take(4)), '%PDF');
    expect(String.fromCharCodes(clientsReport.take(4)), '%PDF');
    expect(String.fromCharCodes(walletListReport.take(4)), '%PDF');
    expect(String.fromCharCodes(walletReport.take(4)), '%PDF');
  });
}
