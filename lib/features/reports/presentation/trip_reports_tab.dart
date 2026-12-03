import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/premium_widgets.dart';
import '../services/report_export_service.dart';

class TripReportsTab extends ConsumerStatefulWidget {
  const TripReportsTab({super.key, required this.tripItem});

  final TripWithSpent tripItem;

  @override
  ConsumerState<TripReportsTab> createState() => _TripReportsTabState();
}

class _TripReportsTabState extends ConsumerState<TripReportsTab> {
  bool _exporting = false;

  String _safeFileName(String prefix, String ext) {
    final cleaned = widget.tripItem.trip.name
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_')
        .toLowerCase();
    return '${prefix}_$cleaned.$ext';
  }

  Future<void> _previewPdf() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final data = await ref
          .read(appDatabaseProvider)
          .getTripReportData(widget.tripItem.trip.id);
      final bytes = await ReportExportService.buildPdfReportBytes(data);
      await Printing.layoutPdf(
        name: _safeFileName('tripledger_report', 'pdf'),
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF preview failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _sharePdf() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final data = await ref
          .read(appDatabaseProvider)
          .getTripReportData(widget.tripItem.trip.id);
      final bytes = await ReportExportService.buildPdfReportBytes(data);
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, _safeFileName('tripledger_report', 'pdf')));
      await file.writeAsBytes(bytes);
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: '${widget.tripItem.trip.name} - Financial Statement',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF share failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportExcel() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final data = await ref
          .read(appDatabaseProvider)
          .getTripReportData(widget.tripItem.trip.id);
      final bytes = ReportExportService.buildExcelReportBytes(data);
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, _safeFileName('tripledger', 'xlsx')));
      await file.writeAsBytes(bytes);
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: '${widget.tripItem.trip.name} - Excel Report',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Excel export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportCsv() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final data = await ref
          .read(appDatabaseProvider)
          .getTripReportData(widget.tripItem.trip.id);
      final csvText = ReportExportService.buildCsvReportString(data);
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, _safeFileName('tripledger', 'csv')));
      await file.writeAsString(csvText);
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: '${widget.tripItem.trip.name} - CSV Export',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('CSV export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _shareSummary() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final data = await ref
          .read(appDatabaseProvider)
          .getTripReportData(widget.tripItem.trip.id);
      final summaryText = ReportExportService.buildShareableTextSummary(data);
      await Share.share(summaryText);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Share failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.tripItem.trip;
    final attachCounts =
        ref.watch(tripAttachmentCountsProvider(trip.id)).valueOrNull ??
            const <String, int>{};
    final totalReceipts =
        attachCounts.values.fold<int>(0, (sum, count) => sum + count);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
      children: [
        PremiumCard(
          gradient: AppColors.heroGradient,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Financial Statement Preview',
                style: TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              const SizedBox(height: 4),
              Text(
                trip.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Total Spent: ${AppFormatters.formatCurrency(widget.tripItem.actualSpent, currencyCode: trip.currencyCode)} • Remaining: ${AppFormatters.formatCurrency(widget.tripItem.remainingBudget, currencyCode: trip.currencyCode)} • Receipts: $totalReceipts',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionHeader(
          title: 'Export & Share',
          subtitle: 'Includes overview, transport, fuel, tolls, budgets & balances',
        ),
        const SizedBox(height: 10),
        PremiumCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_rounded,
                    color: AppColors.expenseCoral),
                title: const Text('PDF Financial Statement'),
                subtitle: const Text('Preview, print, or save as PDF'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _exporting ? null : _previewPdf,
              ),
              const Divider(indent: 56, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.ios_share_rounded,
                    color: AppColors.royalBlue),
                title: const Text('Share PDF File'),
                subtitle: const Text('Send PDF via WhatsApp, Email, Drive'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _exporting ? null : _sharePdf,
              ),
              const Divider(indent: 56, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.table_chart_rounded,
                    color: AppColors.successEmerald),
                title: const Text('Export Excel (.xlsx)'),
                subtitle: const Text('4-sheet workbook: Overview, Expenses, Transport, Travellers'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _exporting ? null : _exportExcel,
              ),
              const Divider(indent: 56, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.grid_on_rounded,
                    color: AppColors.accentTeal),
                title: const Text('Export CSV'),
                subtitle: const Text('Spreadsheet-ready comma-separated ledger'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _exporting ? null : _exportCsv,
              ),
              const Divider(indent: 56, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.text_snippet_rounded,
                    color: AppColors.secondaryPurple),
                title: const Text('Share Text Summary'),
                subtitle: const Text('Quick readable trip & settlement summary'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _exporting ? null : _shareSummary,
              ),
            ],
          ),
        ),
        if (_exporting) ...[
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ],
      ],
    );
  }
}
