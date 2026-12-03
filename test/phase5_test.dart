import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tripledger/app.dart';
import 'package:tripledger/core/database/app_database.dart';
import 'package:tripledger/core/providers/app_providers.dart';
import 'package:tripledger/features/reports/services/report_export_service.dart';

AppDatabase _createInMemoryDb() {
  return AppDatabase.forTesting(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
}

void main() {
  group('Phase 5 - Full Analytics, Reports & Receipts DB Tests', () {
    late AppDatabase db;

    setUp(() {
      db = _createInMemoryDb();
    });

    tearDown(() async {
      await db.close();
    });

    test('computes all 10 analytics datasets accurately', () async {
      final day1 = DateTime(2026, 11, 10, 9, 0);
      final day2 = DateTime(2026, 11, 11, 18, 0);

      final tripId = await db.createTrip(
        name: 'Sikkim Analytics Tour',
        startingLocation: 'Kolkata',
        destination: 'Gangtok',
        departureDate: day1,
        returnDate: day2,
        travellerCount: 2,
        tripType: 'Couple Trip',
        plannedBudget: 20000,
      );

      await db.saveTripBudgetSettings(
        tripId: tripId,
        overallPlanned: 20000,
        categoryBudgets: {
          'Transport': 5000,
          'Accommodation': 8000,
        },
      );

      await db.addFuelEntry(
        tripId: tripId,
        occurredAt: day1,
        quantityLitres: 20,
        pricePerLitre: 100,
        fuelStation: 'Shell',
      );
      await db.addTollEntry(
        tripId: tripId,
        plazaName: 'Dankuni',
        amount: 200,
        occurredAt: day1,
      );
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_accom_hotel',
        title: 'MG Marg Hotel',
        amount: 4000,
        dateTime: day2,
      );
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_food_dinner',
        title: 'Momos & Thukpa',
        amount: 800,
        dateTime: day2,
      );

      final analytics = await db.watchFullAnalytics(tripId: tripId).first;

      expect(analytics.totalSpending, 7000);
      expect(analytics.categorySlices.length, 3);
      expect(analytics.dailySpending.length, 2);
      expect(analytics.spendingTrend.last.cumulativeAmount, 7000);
      expect(analytics.transportBreakdown.length, 2); // Fuel + Tolls & Pass
      expect(analytics.tripComparisons.single.perPersonCost, 3500);
      expect(analytics.budgetVsActual.length, greaterThanOrEqualTo(2));
      expect(analytics.fuelAnalysis.refillCount, 1);
      expect(analytics.fuelAnalysis.totalLitres, 20);
      expect(analytics.fuelAnalysis.avgPricePerLitre, 100);
      expect(analytics.accommodationAnalysis.totalCost, 4000);
      expect(analytics.accommodationAnalysis.bySubCategory['Hotel'], 4000);
    });

    test('manages expense receipt attachments and OCR metadata', () async {
      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Receipt Test Trip',
        startingLocation: 'Delhi',
        destination: 'Jaipur',
        departureDate: now,
        returnDate: now.add(const Duration(days: 2)),
        travellerCount: 1,
        tripType: 'Solo Trip',
        plannedBudget: 10000,
      );
      final expId = await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_accom_hotel',
        title: 'Heritage Stay',
        amount: 3200,
        dateTime: now,
      );

      final imgId = await db.addAttachment(
        ownerType: 'expense',
        ownerId: expId,
        filePath: '/tmp/nonexistent_bill.jpg',
        fileType: 'image',
      );
      await db.addAttachment(
        ownerType: 'expense',
        ownerId: expId,
        filePath: '/tmp/nonexistent_invoice.pdf',
        fileType: 'pdf',
      );
      await db.updateAttachmentOcrJson(imgId, '{"amount":3200}');

      var counts = await db.watchAttachmentCountsForTrip(tripId).first;
      expect(counts[expId], 2);

      final list = await db
          .watchAttachmentsForOwner('expense', expId)
          .first;
      expect(list.length, 2);
      expect(list.any((a) => a.ocrExtractedJson == '{"amount":3200}'), isTrue);

      await db.deleteAttachment(imgId);
      counts = await db.watchAttachmentCountsForTrip(tripId).first;
      expect(counts[expId], 1);
    });

    test('generates valid PDF, Excel, CSV, and Shareable Summary exports',
        () async {
      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Darjeeling Report Trip',
        startingLocation: 'Kolkata',
        destination: 'Darjeeling',
        departureDate: now,
        returnDate: now.add(const Duration(days: 3)),
        travellerCount: 2,
        tripType: 'Friends Trip',
        plannedBudget: 25000,
        isGroupTrip: true,
      );
      await db.addTripMember(tripId: tripId, name: 'Suman');
      await db.addFuelEntry(
        tripId: tripId,
        occurredAt: now,
        quantityLitres: 15,
        pricePerLitre: 105,
        fuelStation: 'HP',
      );
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_accom_hotel',
        title: 'Glenary Stay',
        amount: 6000,
        dateTime: now,
      );

      final reportData = await db.getTripReportData(tripId);

      // 1. PDF bytes check (%PDF header)
      final pdfBytes = await ReportExportService.buildPdfReportBytes(reportData);
      expect(pdfBytes.length, greaterThan(500));
      expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

      // 2. Excel bytes check (decodes cleanly with all 4 sheets)
      final excelBytes = ReportExportService.buildExcelReportBytes(reportData);
      expect(excelBytes.length, greaterThan(500));
      final decoded = Excel.decodeBytes(excelBytes);
      expect(decoded.sheets.keys,
          containsAll(['Overview', 'Expenses', 'Transport_Fuel', 'Travellers']));

      // 3. CSV check
      final csvStr = ReportExportService.buildCsvReportString(reportData);
      expect(csvStr, contains('Glenary Stay'));
      expect(csvStr, contains('Darjeeling Report Trip'));

      // 4. Shareable Summary check
      final summaryText =
          ReportExportService.buildShareableTextSummary(reportData);
      expect(summaryText, contains('Darjeeling Report Trip'));
      expect(summaryText, contains('Settlements:'));
    });
  });

  group('Phase 5 - Analytics Drilldown & Reports UI Tests', () {
    testWidgets('renders Analytics 10-chart view and Trip Reports tab',
        (tester) async {
      final db = _createInMemoryDb();
      addTearDown(db.close);

      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Kashmir Tour',
        startingLocation: 'Delhi',
        destination: 'Srinagar',
        departureDate: now,
        returnDate: now.add(const Duration(days: 4)),
        travellerCount: 2,
        tripType: 'Couple Trip',
        plannedBudget: 40000,
      );
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_accom_hotel',
        title: 'Dal Lake Houseboat',
        amount: 9500,
        dateTime: now,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const TripLedgerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open Analytics tab & test click-to-inspect chip drilldown
      await tester.tap(find.text('Analytics'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('1. Category-wise Expenses (Tap to Inspect)'),
          findsOneWidget);

      await tester.tap(find.textContaining('Accommodation:'));
      await tester.pumpAndSettle();
      expect(find.text('Accommodation Expenses'), findsOneWidget);
      expect(find.text('Dal Lake Houseboat'), findsOneWidget);

      Navigator.of(tester.element(find.text('Accommodation Expenses'))).pop();
      await tester.pumpAndSettle();

      // Open My Trips -> Trip Details -> Reports tab
      await tester.tap(find.text('My Trips'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Trip Details'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      final reportsTab = find.widgetWithText(Tab, 'Reports');
      await tester.ensureVisible(reportsTab);
      await tester.tap(reportsTab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Financial Statement Preview'), findsOneWidget);
      expect(find.text('PDF Financial Statement'), findsOneWidget);
      expect(find.text('Export Excel (.xlsx)'), findsOneWidget);
      expect(find.text('Export CSV'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
