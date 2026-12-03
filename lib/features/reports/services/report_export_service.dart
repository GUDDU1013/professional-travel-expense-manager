import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/database/app_database.dart';
import '../../../core/utils/formatters.dart';

/// Generates PDF financial statements, Excel workbooks, CSV files, and shareable summaries.
abstract final class ReportExportService {
  static String _asciiMoney(double amount, String currencyCode) {
    final formatted = NumberFormat('#,##0.##').format(amount);
    return '$currencyCode $formatted';
  }

  static String _pdfSafe(String input) {
    return input
        .replaceAll('→', '->')
        .replaceAll('•', '-')
        .replaceAll('–', '-');
  }

  /// Generates a complete multi-section PDF Financial Statement.
  static Future<Uint8List> buildPdfReportBytes(TripReportData data) async {
    final doc = pw.Document();
    final trip = data.tripItem.trip;
    final code = trip.currencyCode;

    final groupTotals = <String, double>{};
    for (final item in data.expenses) {
      final g = item.category.parentGroup;
      groupTotals[g] = (groupTotals[g] ?? 0.0) + item.expense.amount;
    }

    final dailyTotals = <String, double>{};
    for (final item in data.expenses) {
      final key = AppFormatters.formatDate(item.expense.occurredAt);
      dailyTotals[key] = (dailyTotals[key] ?? 0.0) + item.expense.amount;
    }

    final primary = PdfColor.fromInt(0xFF1E3A8A);
    final accent = PdfColor.fromInt(0xFF0D9488);
    final lightBg = PdfColor.fromInt(0xFFF1F5F9);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 10),
          child: pw.Text(
            'TripLedger Financial Statement | Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ),
        build: (ctx) => [
          // Header Banner
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: primary,
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'TRIPLEDGER FINANCIAL STATEMENT',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Status: ${trip.status}',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  _pdfSafe(trip.name),
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  '${_pdfSafe(data.tripItem.routeSummary)}  |  ${AppFormatters.formatDate(trip.departureDate)} - ${AppFormatters.formatDate(trip.returnDate)} (${data.tripItem.durationDays} Days)',
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          // Executive Summary Table
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 9.5,
            ),
            headerDecoration: pw.BoxDecoration(color: accent),
            cellStyle: const pw.TextStyle(fontSize: 9.5),
            headers: const ['Metric', 'Value', 'Metric', 'Value'],
            data: [
              [
                'Total Actual Expense',
                _asciiMoney(data.tripItem.actualSpent, code),
                'Planned Budget',
                _asciiMoney(trip.plannedBudget, code),
              ],
              [
                'Final Balance / Variance',
                _asciiMoney(data.tripItem.remainingBudget, code),
                'Per Person (${trip.travellerCount})',
                _asciiMoney(data.tripItem.perPersonAverage, code),
              ],
              [
                'Total Transport Cost',
                _asciiMoney(data.transportSummary.totalTransportCost, code),
                'Fuel Total (${data.transportSummary.totalFuelLitres.toStringAsFixed(1)} L)',
                _asciiMoney(data.transportSummary.totalFuelCost, code),
              ],
              [
                'Tolls & Pass Share',
                _asciiMoney(
                  data.transportSummary.totalTollCost +
                      data.transportSummary.totalAnnualPassAllocated,
                  code,
                ),
                'Receipts Attached',
                '${data.attachmentCount}',
              ],
            ],
          ),
          pw.SizedBox(height: 16),

          // Category Breakdown + Bar visual
          if (groupTotals.isNotEmpty) ...[
            pw.Text(
              'Category Breakdown & Budget Comparison',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              headerDecoration: pw.BoxDecoration(color: lightBg),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: const ['Category', 'Planned', 'Actual', 'Share %'],
              data: data.budgetSummary.categoryBudgets
                  .where((b) => b.planned > 0 || b.spent > 0)
                  .map((b) {
                final share = data.tripItem.actualSpent > 0
                    ? (b.spent / data.tripItem.actualSpent) * 100
                    : 0.0;
                return [
                  b.label,
                  _asciiMoney(b.planned, code),
                  _asciiMoney(b.spent, code),
                  '${share.toStringAsFixed(1)}%',
                ];
              }).toList(),
            ),
            pw.SizedBox(height: 16),
          ],

          // Transport, Fuel & Toll Summary
          if (data.transportSummary.timelineItems.isNotEmpty) ...[
            pw.Text(
              'Transport, Fuel & Toll Summary',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              headerDecoration: pw.BoxDecoration(color: lightBg),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              headers: const ['Type', 'Details', 'Date', 'Payment', 'Amount'],
              data: data.transportSummary.timelineItems.map((item) {
                return [
                  item.badge ?? 'Transport',
                  _pdfSafe(item.title),
                  AppFormatters.formatShortDate(item.occurredAt),
                  item.paymentMethod,
                  _asciiMoney(item.amount, code),
                ];
              }).toList(),
            ),
            pw.SizedBox(height: 16),
          ],

          // Traveller Contributions & Settlements
          if (data.groupSummary.memberLedgers.length > 1) ...[
            pw.Text(
              'Traveller Contributions & Settlements',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              headerDecoration: pw.BoxDecoration(color: lightBg),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: const ['Traveller', 'Total Paid', 'Fair Share', 'Net Balance'],
              data: data.groupSummary.memberLedgers.map((m) {
                return [
                  m.name,
                  _asciiMoney(m.totalPaid, code),
                  _asciiMoney(m.totalShare, code),
                  _asciiMoney(m.netBalance, code),
                ];
              }).toList(),
            ),
            if (data.groupSummary.suggestedTransfers.isNotEmpty) ...[
              pw.SizedBox(height: 6),
              pw.Text(
                'Pending Settlements: ${data.groupSummary.suggestedTransfers.map((t) => '${t.fromName} -> ${t.toName}: ${_asciiMoney(t.amount, code)}').join(' | ')}',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: primary,
                ),
              ),
            ],
            pw.SizedBox(height: 16),
          ],

          // Daily Totals Summary
          if (dailyTotals.isNotEmpty) ...[
            pw.Text(
              'Daily Expense Summary',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              headerDecoration: pw.BoxDecoration(color: lightBg),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: const ['Date', 'Total Spent'],
              data: dailyTotals.entries
                  .map((e) => [e.key, _asciiMoney(e.value, code)])
                  .toList(),
            ),
            pw.SizedBox(height: 16),
          ],

          // Full Expenses Ledger
          if (data.expenses.isNotEmpty) ...[
            pw.Text(
              'Itemized Expense Ledger (${data.expenses.length} entries)',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              headerDecoration: pw.BoxDecoration(color: lightBg),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              headers: const ['Date', 'Title', 'Category', 'Method', 'Amount'],
              data: data.expenses.map((item) {
                return [
                  AppFormatters.formatShortDate(item.expense.occurredAt),
                  _pdfSafe(item.expense.title),
                  _pdfSafe(item.category.name),
                  item.expense.paymentMethod,
                  _asciiMoney(item.expense.amount, code),
                ];
              }).toList(),
            ),
          ],
        ],
      ),
    );

    return doc.save();
  }

  /// Generates a multi-sheet .xlsx Excel workbook.
  static Uint8List buildExcelReportBytes(TripReportData data) {
    final excel = Excel.createExcel();
    final trip = data.tripItem.trip;
    final code = trip.currencyCode;

    // Sheet 1: Overview & Budgets
    final overviewSheet = excel['Overview'];
    if (excel.sheets.containsKey('Sheet1')) {
      excel.delete('Sheet1');
    }
    overviewSheet.appendRow([
      TextCellValue('Trip Name'),
      TextCellValue(trip.name),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Route'),
      TextCellValue(data.tripItem.routeSummary),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Dates'),
      TextCellValue(
        '${AppFormatters.formatDate(trip.departureDate)} - ${AppFormatters.formatDate(trip.returnDate)}',
      ),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Currency'),
      TextCellValue(code),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Planned Budget'),
      DoubleCellValue(trip.plannedBudget),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Total Actual Spent'),
      DoubleCellValue(data.tripItem.actualSpent),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Remaining Balance'),
      DoubleCellValue(data.tripItem.remainingBudget),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Total Transport Cost'),
      DoubleCellValue(data.transportSummary.totalTransportCost),
    ]);

    // Sheet 2: Expenses
    final expSheet = excel['Expenses'];
    expSheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Title'),
      TextCellValue('Category Group'),
      TextCellValue('Sub-Category'),
      TextCellValue('Payment Method'),
      TextCellValue('Location'),
      TextCellValue('Original Currency'),
      TextCellValue('Original Amount'),
      TextCellValue('Converted Amount ($code)'),
    ]);
    for (final item in data.expenses) {
      expSheet.appendRow([
        TextCellValue(AppFormatters.formatDate(item.expense.occurredAt)),
        TextCellValue(item.expense.title),
        TextCellValue(item.category.parentGroup),
        TextCellValue(item.category.name),
        TextCellValue(item.expense.paymentMethod),
        TextCellValue(item.expense.location),
        TextCellValue(item.expense.originalCurrency),
        DoubleCellValue(item.expense.originalAmount),
        DoubleCellValue(item.expense.amount),
      ]);
    }

    // Sheet 3: Transport & Fuel
    final trSheet = excel['Transport_Fuel'];
    trSheet.appendRow([
      TextCellValue('Type'),
      TextCellValue('Title'),
      TextCellValue('Details'),
      TextCellValue('Date'),
      TextCellValue('Payment Method'),
      TextCellValue('Amount ($code)'),
    ]);
    for (final item in data.transportSummary.timelineItems) {
      trSheet.appendRow([
        TextCellValue(item.badge ?? 'Transport'),
        TextCellValue(item.title),
        TextCellValue(item.subtitle),
        TextCellValue(AppFormatters.formatDate(item.occurredAt)),
        TextCellValue(item.paymentMethod),
        DoubleCellValue(item.amount),
      ]);
    }

    // Sheet 4: Travellers & Settlements
    final trvSheet = excel['Travellers'];
    trvSheet.appendRow([
      TextCellValue('Traveller'),
      TextCellValue('Initial Contribution'),
      TextCellValue('Paid Expenses'),
      TextCellValue('Fair Share'),
      TextCellValue('Net Balance'),
    ]);
    for (final m in data.groupSummary.memberLedgers) {
      trvSheet.appendRow([
        TextCellValue(m.name),
        DoubleCellValue(m.initialContribution),
        DoubleCellValue(m.paidExpenses),
        DoubleCellValue(m.totalShare),
        DoubleCellValue(m.netBalance),
      ]);
    }

    final encoded = excel.encode();
    return Uint8List.fromList(encoded ?? const []);
  }

  /// Generates RFC-4180 CSV export string.
  static String buildCsvReportString(TripReportData data) {
    final code = data.tripItem.trip.currencyCode;
    final rows = <List<dynamic>>[
      [
        'Trip',
        'Date',
        'Title',
        'Category Group',
        'Category',
        'Payment Method',
        'Location',
        'Original Currency',
        'Original Amount',
        'Amount ($code)',
      ],
      for (final item in data.expenses)
        [
          data.tripItem.trip.name,
          AppFormatters.formatDate(item.expense.occurredAt),
          item.expense.title,
          item.category.parentGroup,
          item.category.name,
          item.expense.paymentMethod,
          item.expense.location,
          item.expense.originalCurrency,
          item.expense.originalAmount,
          item.expense.amount,
        ],
    ];
    return const ListToCsvConverter().convert(rows);
  }

  /// Generates a clean shareable text summary for WhatsApp / Messaging.
  static String buildShareableTextSummary(TripReportData data) {
    final trip = data.tripItem.trip;
    final code = trip.currencyCode;
    final buf = StringBuffer()
      ..writeln('TripLedger Summary: ${trip.name}')
      ..writeln('Route: ${data.tripItem.routeSummary}')
      ..writeln(
        'Dates: ${AppFormatters.formatDate(trip.departureDate)} - ${AppFormatters.formatDate(trip.returnDate)}',
      )
      ..writeln(
        'Total Spent: ${AppFormatters.formatCurrency(data.tripItem.actualSpent, currencyCode: code)}',
      )
      ..writeln(
        'Planned Budget: ${AppFormatters.formatCurrency(trip.plannedBudget, currencyCode: code)}',
      )
      ..writeln(
        'Remaining: ${AppFormatters.formatCurrency(data.tripItem.remainingBudget, currencyCode: code)}',
      )
      ..writeln(
        'Transport: ${AppFormatters.formatCurrency(data.transportSummary.totalTransportCost, currencyCode: code)} (Fuel: ${AppFormatters.formatCurrency(data.transportSummary.totalFuelCost, currencyCode: code)})',
      );

    if (data.groupSummary.suggestedTransfers.isNotEmpty) {
      buf.writeln('\nSettlements:');
      for (final t in data.groupSummary.suggestedTransfers) {
        buf.writeln(
          '- ${t.fromName} -> ${t.toName}: ${AppFormatters.formatCurrency(t.amount, currencyCode: code)}',
        );
      }
    }
    return buf.toString().trim();
  }
}
