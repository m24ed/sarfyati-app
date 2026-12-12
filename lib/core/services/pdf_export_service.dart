import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/domain_models.dart';
import '../utils/financial_calculations.dart';
import '../utils/formatters.dart';

class PdfReceiptImage {
  const PdfReceiptImage({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

class AccountExpensePdfSection {
  const AccountExpensePdfSection({
    required this.list,
    required this.expenses,
  });

  final ExpenseListRecord list;
  final List<ExpenseRecord> expenses;
}

class ExpenseListPdfSection {
  const ExpenseListPdfSection({
    required this.title,
    required this.expenses,
    this.receipts = const [],
  });

  final String title;
  final List<ExpenseRecord> expenses;
  final List<PdfReceiptImage> receipts;

  double get total => expenses.fold<double>(0, (sum, item) => sum + item.total);
}

class WalletExpensePdfSection {
  const WalletExpensePdfSection({
    required this.list,
    required this.expenses,
    this.receipts = const [],
  });

  final ExpenseListRecord list;
  final List<ExpenseRecord> expenses;
  final List<PdfReceiptImage> receipts;

  double get total => expenses.fold<double>(0, (sum, item) => sum + item.total);
}

class PdfExportService {
  const PdfExportService._();

  static Future<pw.ThemeData> _theme() async {
    final regular = await rootBundle.load(
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    );
    final bold = await rootBundle.load(
      'assets/fonts/IBMPlexSansArabic-Bold.ttf',
    );
    return pw.ThemeData.withFont(
      base: pw.Font.ttf(regular),
      bold: pw.Font.ttf(bold),
    );
  }

  static Future<Uint8List> buildExpenseSummary({
    required FinancialAccount account,
    required double receivedAdvancesTotal,
    required double expensesTotal,
    required List<ExpenseListRecord> lists,
  }) async {
    final document = pw.Document();
    final theme = await _theme();
    final mainLists = sortListsForDisplay(
      lists.where((list) => list.kind == ListKind.regular),
    );
    final savedResult = account.summaryClosed ? account.finalSummary : null;
    final fundBalance = savedResult ??
        calculateFundSummary(
          receivedAdvancesTotal: receivedAdvancesTotal,
          expensesTotal: expensesTotal,
        );
    document.addPage(
      pw.MultiPage(
        pageTheme: _pageTheme(theme),
        header: (_) => _header('خلاصة صرفيات', account.name),
        footer: _footer,
        build: (_) => [
          _metric('مجموع المصاريف', formatAmount(expensesTotal)),
          pw.SizedBox(height: 10),
          _metric(
            'مجموع السلف المستلمة',
            formatAmount(receivedAdvancesTotal),
          ),
          pw.SizedBox(height: 10),
          _metric(
            'الصندوق (السلف المستلمة - المصاريف)',
            formatAmount(fundBalance),
            backgroundColor: fundBalance > 0
                ? const PdfColor.fromInt(0xFFE8F5E9)
                : fundBalance < 0
                    ? const PdfColor.fromInt(0xFFFFEBEE)
                    : null,
            borderColor: fundBalance > 0
                ? const PdfColor.fromInt(0xFFA5D6A7)
                : fundBalance < 0
                    ? const PdfColor.fromInt(0xFFEF9A9A)
                    : null,
            valueColor: fundBalance > 0
                ? const PdfColor.fromInt(0xFF1B5E20)
                : fundBalance < 0
                    ? const PdfColor.fromInt(0xFFB71C1C)
                    : null,
          ),
          pw.SizedBox(height: 22),
          pw.Text(
            'القوائم الرئيسية',
            style: pw.TextStyle(
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
              color: const PdfColor.fromInt(0xFF111A3D),
            ),
          ),
          pw.SizedBox(height: 10),
          if (mainLists.isEmpty)
            _emptyMessage('لا توجد قوائم رئيسية في هذا الحساب.')
          else
            ...mainLists.indexed.map(
              (entry) => _summaryListRow(
                entry.$2.name,
                entry.$2.total,
                shaded: entry.$1.isOdd,
              ),
            ),
        ],
      ),
    );
    return document.save();
  }

  static Future<Uint8List> buildClientsReport({
    required List<ClientOverview> clients,
    required DateTime generatedAt,
  }) async {
    final document = pw.Document();
    final theme = await _theme();
    document.addPage(
      pw.MultiPage(
        pageTheme: _pageTheme(theme),
        header: (_) => _header('كشف العملاء', '${clients.length} عميل'),
        footer: _footer,
        build: (_) => [
          _infoRow('التاريخ', formatDate(generatedAt)),
          pw.SizedBox(height: 14),
          if (clients.isEmpty)
            _emptyMessage('لا توجد بيانات عملاء.')
          else
            ...clients.expand(
              (overview) => _clientOverviewSection(overview),
            ),
        ],
      ),
    );
    return document.save();
  }

  static Future<Uint8List> buildClientReport({
    required ClientOverview overview,
    required DateTime generatedAt,
  }) async {
    final document = pw.Document();
    final theme = await _theme();
    document.addPage(
      pw.MultiPage(
        pageTheme: _pageTheme(theme),
        header: (_) => _header('بيانات العميل', overview.client.name),
        footer: _footer,
        build: (_) => [
          if (overview.client.email.isNotEmpty)
            _infoRow('البريد الإلكتروني', overview.client.email),
          _infoRow('التاريخ', formatDate(generatedAt)),
          pw.SizedBox(height: 12),
          pw.Row(
            children: [
              pw.Expanded(
                child: _metric(
                  'إجمالي السلف (${overview.advancesCount})',
                  formatAmount(overview.advancesTotal),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _metric(
                  overview.remainingBalance < 0 ? 'يطلب' : 'إجمالي المتبقي',
                  formatAmount(overview.remainingBalance.abs()),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'الحسابات المالية',
            style: pw.TextStyle(
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
              color: const PdfColor.fromInt(0xFF111A3D),
            ),
          ),
          pw.SizedBox(height: 10),
          if (overview.accounts.isEmpty)
            _emptyMessage('العميل غير مضاف إلى أي حساب مالي.')
          else
            _clientAccountsTable(overview.accounts),
        ],
      ),
    );
    return document.save();
  }

  static Future<Uint8List> buildExpenseList({
    required FinancialAccount account,
    required ExpenseListRecord list,
    required List<ExpenseRecord> expenses,
    required DateTime generatedAt,
    List<ExpenseListPdfSection> sections = const [],
    List<PdfReceiptImage> receipts = const [],
  }) async {
    final showFunding = list.kind != ListKind.private ||
        kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS);
    final document = pw.Document();
    final theme = await _theme();
    final total = expenses.fold<double>(0, (sum, item) => sum + item.total);
    document.addPage(
      pw.MultiPage(
        pageTheme: _pageTheme(theme),
        header: (context) => context.pageNumber == 1
            ? _header(list.name, account.name)
            : pw.SizedBox(),
        footer: _footer,
        build: (_) => [
          _metric(
            'المجموع الكلي',
            formatAmount(total),
          ),
          pw.SizedBox(height: 20),
          if (sections.isEmpty)
            _expenseTable(expenses, showFunding: showFunding)
          else
            ...sections.expand(
              (section) => [
                _expenseSectionHeader(section.title, section.total),
                pw.SizedBox(height: 8),
                if (section.expenses.isEmpty)
                  _emptyMessage('لا توجد مشتريات في هذه القائمة.')
                else
                  _expenseTable(section.expenses, showFunding: showFunding),
                ..._receiptWidgets(section.receipts),
                pw.SizedBox(height: 18),
              ],
            ),
          ..._receiptWidgets(receipts),
        ],
      ),
    );
    return document.save();
  }

  static Future<Uint8List> buildAccountExpenseReport({
    required FinancialAccount account,
    required List<AccountExpensePdfSection> sections,
    required DateTime generatedAt,
  }) async {
    final document = pw.Document();
    final theme = await _theme();
    final regularSections = sections
        .where((section) => section.list.kind == ListKind.regular)
        .toList();
    final expensesTotal = regularSections.fold<double>(
      0,
      (sum, section) => sum + section.list.total,
    );
    document.addPage(
      pw.MultiPage(
        pageTheme: _pageTheme(theme),
        header: (_) => _header('كشف حساب', account.name),
        footer: _footer,
        build: (_) => [
          _metadata(
            date: formatDate(generatedAt),
          ),
          pw.SizedBox(height: 12),
          _metric('مجموع الصرفيات', formatAmount(expensesTotal)),
          pw.SizedBox(height: 20),
          if (regularSections.isEmpty)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(18),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Text(
                'لا توجد قوائم صرفيات في هذا الحساب.',
                textAlign: pw.TextAlign.center,
              ),
            ),
          ...regularSections.expand(
            (section) => [
              pw.Header(
                level: 1,
                margin: const pw.EdgeInsets.only(top: 8, bottom: 10),
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: pw.BoxDecoration(
                  color: const PdfColor.fromInt(0xFFEDF0FF),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        section.list.name,
                        style: pw.TextStyle(
                          fontSize: 13.5,
                          fontWeight: pw.FontWeight.bold,
                          color: const PdfColor.fromInt(0xFF111A3D),
                        ),
                      ),
                    ),
                    pw.Text(
                      formatAmount(section.list.total),
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        color: const PdfColor.fromInt(0xFF4967F0),
                      ),
                    ),
                  ],
                ),
              ),
              if (section.expenses.isEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 12),
                  child: pw.Text(
                    'لا توجد تفاصيل مصروفات في هذه القائمة.',
                    style: const pw.TextStyle(color: PdfColors.grey600),
                  ),
                )
              else
                _expenseTable(section.expenses),
              pw.SizedBox(height: 16),
            ],
          ),
        ],
      ),
    );
    return document.save();
  }

  static Future<Uint8List> buildWalletExpenseList({
    required ExpenseListRecord list,
    required List<ExpenseRecord> expenses,
    required DateTime generatedAt,
    List<PdfReceiptImage> receipts = const [],
  }) async {
    final document = pw.Document();
    final theme = await _theme();
    final total = expenses.fold<double>(0, (sum, item) => sum + item.total);
    document.addPage(
      pw.MultiPage(
        pageTheme: _pageTheme(theme),
        header: (context) => context.pageNumber == 1
            ? _walletHeader(list.name, 'قائمة صرفيات المحفظة')
            : pw.SizedBox(),
        footer: _footer,
        build: (_) => [
          _walletMetadata(formatDate(generatedAt)),
          pw.SizedBox(height: 12),
          _walletMetric('مجموع صرفيات القائمة', formatAmount(total)),
          pw.SizedBox(height: 20),
          if (expenses.isEmpty)
            _walletEmptyMessage('لا توجد مشتريات في هذه القائمة.')
          else
            _expenseTable(
              expenses,
              headerColor: const PdfColor.fromInt(0xFF4967F0),
              shadedColor: const PdfColor.fromInt(0xFFF5F7FF),
            ),
          ..._receiptWidgets(receipts),
        ],
      ),
    );
    return document.save();
  }

  static Future<Uint8List> buildWalletExpenseReport({
    required double availableBalance,
    required List<WalletExpensePdfSection> sections,
    required DateTime generatedAt,
    List<PdfReceiptImage> receipts = const [],
  }) async {
    final document = pw.Document();
    final theme = await _theme();
    final reportSections = sections
        .where((section) =>
            section.expenses.isNotEmpty || section.receipts.isNotEmpty)
        .toList(growable: false);
    final expensesTotal = reportSections.fold<double>(
      0,
      (sum, section) => sum + section.total,
    );
    document.addPage(
      pw.MultiPage(
        pageTheme: _pageTheme(theme),
        header: (context) => context.pageNumber == 1
            ? _walletHeader('كشف صرفيات المحفظة', 'المحفظة الشخصية')
            : pw.SizedBox(),
        footer: _footer,
        build: (_) => [
          _walletMetadata(formatDate(generatedAt)),
          pw.SizedBox(height: 12),
          pw.Row(
            children: [
              pw.Expanded(
                child: _walletMetric(
                  'الرصيد المتاح',
                  formatAmount(availableBalance),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _walletMetric(
                  'مجموع صرفيات القوائم',
                  formatAmount(expensesTotal),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 20),
          if (reportSections.isEmpty)
            _walletEmptyMessage('لا توجد قوائم صرفيات في المحفظة.')
          else
            ...reportSections.expand((section) {
              return [
                _walletSectionHeader(section.list.name, section.total),
                pw.SizedBox(height: 8),
                _expenseTable(
                  section.expenses,
                  headerColor: const PdfColor.fromInt(0xFF4967F0),
                  shadedColor: const PdfColor.fromInt(0xFFF5F7FF),
                ),
                ..._receiptWidgets(section.receipts),
                pw.SizedBox(height: 18),
              ];
            }),
          ..._receiptWidgets(receipts),
        ],
      ),
    );
    return document.save();
  }

  static Future<void> share(Uint8List bytes, String filename) {
    return Printing.sharePdf(bytes: bytes, filename: filename);
  }

  static pw.PageTheme _pageTheme(pw.ThemeData theme) => pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(34, 34, 34, 32),
        theme: theme,
        textDirection: pw.TextDirection.rtl,
      );

  static pw.Widget _walletHeader(String title, String subtitle) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFF111A3D),
          border: pw.Border.all(
            color: const PdfColor.fromInt(0xFF4967F0),
            width: 1.2,
          ),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 21,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Text(
              subtitle,
              style: const pw.TextStyle(
                fontSize: 11.5,
                color: PdfColor.fromInt(0xFFADB9FF),
              ),
            ),
          ],
        ),
      );

  static pw.Widget _walletMetadata(String date) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFF5F7FF),
          borderRadius: pw.BorderRadius.circular(8),
          border: pw.Border.all(color: const PdfColor.fromInt(0xFFDCE2F5)),
        ),
        child: pw.Row(
          children: [
            pw.Text(
              'تاريخ التقرير',
              style: pw.TextStyle(color: PdfColors.grey600),
            ),
            pw.SizedBox(width: 8),
            pw.Text(date, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          ],
        ),
      );

  static pw.Widget _walletMetric(String label, String value) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFEDF0FF),
          border: pw.Border.all(color: const PdfColor.fromInt(0xFFCDD5FF)),
        ),
        child: pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(
                label,
                style: const pw.TextStyle(color: PdfColor.fromInt(0xFF344BCA)),
              ),
            ),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: const PdfColor.fromInt(0xFF4967F0),
              ),
            ),
          ],
        ),
      );

  static pw.Widget _walletSectionHeader(String title, double total) =>
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFEDF0FF),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: const PdfColor.fromInt(0xFF111A3D),
                ),
              ),
            ),
            pw.Text(
              formatAmount(total),
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: const PdfColor.fromInt(0xFF4967F0),
              ),
            ),
          ],
        ),
      );

  static pw.Widget _walletEmptyMessage(String message) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(16),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFF5F7FF),
          borderRadius: pw.BorderRadius.circular(8),
          border: pw.Border.all(color: const PdfColor.fromInt(0xFFDCE2F5)),
        ),
        child: pw.Text(
          message,
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(color: PdfColor.fromInt(0xFF526080)),
        ),
      );

  static pw.Widget _expenseSectionHeader(String title, double total) =>
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFEDF0FF),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: const PdfColor.fromInt(0xFF111A3D),
                ),
              ),
            ),
            pw.Text(
              formatAmount(total),
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: const PdfColor.fromInt(0xFF4967F0),
              ),
            ),
          ],
        ),
      );

  static pw.Widget _header(String title, String subtitle) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFF111A3D),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(title,
                style: pw.TextStyle(
                  fontSize: 21,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                )),
            pw.SizedBox(height: 5),
            pw.Text(subtitle,
                style: const pw.TextStyle(
                  fontSize: 11.5,
                  color: PdfColor.fromInt(0xFFADB9FF),
                )),
          ],
        ),
      );

  static pw.Widget _footer(pw.Context context) => pw.Align(
        alignment: pw.Alignment.center,
        child: pw.Text(
          'صفحة ${context.pageNumber} من ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
        ),
      );

  static pw.Widget _infoRow(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 7),
        child: pw.Row(
          children: [
            pw.SizedBox(width: 130, child: pw.Text(label)),
            pw.Expanded(
              child: pw.Text(value,
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            ),
          ],
        ),
      );

  static pw.Widget _emptyMessage(String message) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(16),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFF7F7FA),
          borderRadius: pw.BorderRadius.circular(8),
          border: pw.Border.all(color: const PdfColor.fromInt(0xFFE5E4EA)),
        ),
        child: pw.Text(
          message,
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(color: PdfColors.grey600),
        ),
      );

  static pw.Widget _summaryListRow(
    String name,
    double total, {
    required bool shaded,
  }) =>
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        decoration: pw.BoxDecoration(
          color: shaded ? const PdfColor.fromInt(0xFFF7F7FA) : PdfColors.white,
          border: const pw.Border(
            bottom: pw.BorderSide(color: PdfColor.fromInt(0xFFE4E2EA)),
          ),
        ),
        child: pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(
                name,
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
            ),
            pw.Text(
              formatAmount(total),
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: const PdfColor.fromInt(0xFF4967F0),
              ),
            ),
          ],
        ),
      );

  static List<pw.Widget> _clientOverviewSection(ClientOverview overview) => [
        pw.Header(
          level: 1,
          margin: const pw.EdgeInsets.only(top: 8, bottom: 8),
          padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: pw.BoxDecoration(
            color: const PdfColor.fromInt(0xFFEDF0FF),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      overview.client.name,
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        color: const PdfColor.fromInt(0xFF111A3D),
                      ),
                    ),
                    if (overview.client.email.isNotEmpty)
                      pw.Text(
                        overview.client.email,
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.grey600,
                        ),
                      ),
                  ],
                ),
              ),
              pw.Text(
                '${overview.accounts.length} حساب',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
        ),
        if (overview.accounts.isEmpty)
          _emptyMessage('غير مضاف إلى حساب مالي.')
        else
          _clientAccountsTable(overview.accounts),
        pw.SizedBox(height: 16),
      ];

  static pw.Widget _clientAccountsTable(
    List<ClientAccountSummary> accounts,
  ) {
    final rows = <pw.TableRow>[
      _tableRow(
        const [
          'القوائم المحتسبة',
          'رصيد العميل',
          'مجموع السلف',
          'عدد السلف',
          'الحساب المالي',
        ],
        header: true,
      ),
      ...accounts.indexed.map(
        (entry) => _tableRow(
          [
            '${entry.$2.listsCount}',
            formatClientBalance(entry.$2.remainingBalance),
            formatAmount(entry.$2.advancesTotal),
            '${entry.$2.advancesCount}',
            entry.$2.account.name,
          ],
          shaded: entry.$1.isOdd,
        ),
      ),
    ];
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: .7),
      columnWidths: const {
        0: pw.FlexColumnWidth(.85),
        1: pw.FlexColumnWidth(1.25),
        2: pw.FlexColumnWidth(1.25),
        3: pw.FlexColumnWidth(.75),
        4: pw.FlexColumnWidth(1.7),
      },
      children: rows,
    );
  }

  static pw.Widget _metadata({
    required String date,
  }) =>
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFF7F7FA),
          borderRadius: pw.BorderRadius.circular(8),
          border: pw.Border.all(color: const PdfColor.fromInt(0xFFE5E4EA)),
        ),
        child: pw.Row(
          children: [
            pw.Text(
              'التاريخ',
              style: const pw.TextStyle(color: PdfColors.grey600),
            ),
            pw.SizedBox(width: 8),
            pw.Text(
              date,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
          ],
        ),
      );

  static pw.Widget _metric(
    String label,
    String value, {
    PdfColor? backgroundColor,
    PdfColor? borderColor,
    PdfColor? valueColor,
  }) =>
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: pw.BoxDecoration(
          color: backgroundColor ?? const PdfColor.fromInt(0xFFEDF0FF),
          border: pw.Border.all(
            color: borderColor ?? const PdfColor.fromInt(0xFFCDD5FF),
          ),
        ),
        child: pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(
                label,
                style: const pw.TextStyle(color: PdfColors.grey700),
              ),
            ),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: valueColor ?? const PdfColor.fromInt(0xFF344BCA),
              ),
            ),
          ],
        ),
      );

  static pw.Widget _expenseTable(
    List<ExpenseRecord> expenses, {
    bool showFunding = true,
    PdfColor headerColor = const PdfColor.fromInt(0xFF4967F0),
    PdfColor shadedColor = const PdfColor.fromInt(0xFFF8F8FB),
  }) {
    final rows = <pw.TableRow>[
      _tableRow(
        [
          'التاريخ',
          if (showFunding) 'مصدر الصرف',
          'السعر الكلي',
          'السعر المفرد',
          'التفاصيل',
          'العدد',
        ],
        header: true,
        headerColor: headerColor,
        shadedColor: shadedColor,
      ),
      ...expenses.indexed.map(
        (entry) => _tableRow(
          [
            formatDate(entry.$2.date),
            if (showFunding) entry.$2.fundingLabel,
            formatAmount(entry.$2.total),
            formatAmount(entry.$2.unitPrice),
            entry.$2.itemName,
            formatEditableAmount(entry.$2.quantity),
          ],
          shaded: entry.$1.isOdd,
          headerColor: headerColor,
          shadedColor: shadedColor,
        ),
      ),
    ];
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: .7),
      columnWidths: <pw.TableColumnWidth>[
        const pw.FlexColumnWidth(1.35),
        if (showFunding) const pw.FlexColumnWidth(.75),
        const pw.FlexColumnWidth(1.1),
        const pw.FlexColumnWidth(1.1),
        const pw.FlexColumnWidth(1.7),
        const pw.FlexColumnWidth(.7),
      ].asMap(),
      children: rows,
    );
  }

  static List<pw.Widget> _receiptWidgets(List<PdfReceiptImage> receipts) {
    if (receipts.isEmpty) return const [];
    return [
      pw.SizedBox(height: 18),
      pw.Header(
        level: 1,
        child: pw.Text('صور الفواتير'),
      ),
      ...receipts.expand((receipt) => [
            pw.Text(
              receipt.name,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.Container(
              width: double.infinity,
              height: 300,
              alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              padding: const pw.EdgeInsets.all(8),
              child: pw.Image(
                pw.MemoryImage(receipt.bytes),
                fit: pw.BoxFit.contain,
              ),
            ),
            pw.SizedBox(height: 16),
          ]),
    ];
  }

  static pw.TableRow _tableRow(
    List<String> values, {
    bool header = false,
    bool shaded = false,
    PdfColor headerColor = const PdfColor.fromInt(0xFF4967F0),
    PdfColor shadedColor = const PdfColor.fromInt(0xFFF8F8FB),
  }) =>
      pw.TableRow(
        repeat: header,
        decoration: header
            ? pw.BoxDecoration(color: headerColor)
            : shaded
                ? pw.BoxDecoration(color: shadedColor)
                : null,
        children: values
            .map(
              (value) => pw.Padding(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                child: pw.Text(
                  value,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: header ? 9 : 8.6,
                    color: header ? PdfColors.white : PdfColors.black,
                    fontWeight:
                        header ? pw.FontWeight.bold : pw.FontWeight.normal,
                  ),
                ),
              ),
            )
            .toList(),
      );
}
