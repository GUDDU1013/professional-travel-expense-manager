import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tripledger/app.dart';
import 'package:tripledger/core/constants/app_constants.dart';
import 'package:tripledger/core/database/app_database.dart';
import 'package:tripledger/core/providers/app_providers.dart';

void main() {
  group('Phase 1 - Database & Dashboard Calculations', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('seeds reference data without dummy trips or expenses', () async {
      final user = await db.watchPrimaryUser().first;
      expect(user, isNotNull);
      expect(user!.defaultCurrency, 'INR');

      final categories = await db.watchAllCategories().first;
      expect(categories.length, DefaultCategories.all.length);

      final summary = await db.watchDashboardSummary().first;
      expect(summary.totalTrips, 0);
      expect(summary.activeTrips, 0);
      expect(summary.completedTrips, 0);
      expect(summary.totalTravelExpenses, 0);
      expect(summary.monthlyTravelExpenses, 0);
      expect(summary.averageCostPerTrip, 0);
      expect(summary.upcomingTrips, isEmpty);
      expect(summary.recentTransactions, isEmpty);
    });

    test('creating trips and expenses updates dashboard metrics accurately', () async {
      final now = DateTime.now();

      final trip1Id = await db.createTrip(
        name: 'Darjeeling Road Trip',
        startingLocation: 'Kolkata',
        destination: 'Darjeeling',
        departureDate: now,
        returnDate: now.add(const Duration(days: 4)),
        travellerCount: 3,
        tripType: 'Road Trip',
        plannedBudget: 25000,
        status: 'Ongoing',
      );

      await db.createTrip(
        name: 'Puri Weekend',
        startingLocation: 'Howrah',
        destination: 'Puri',
        departureDate: now.subtract(const Duration(days: 30)),
        returnDate: now.subtract(const Duration(days: 27)),
        travellerCount: 2,
        tripType: 'Family Trip',
        plannedBudget: 12000,
        status: 'Completed',
      );

      await db.addExpense(
        tripId: trip1Id,
        categoryId: 'cat_transport_fuel',
        title: 'HP Petrol Refill',
        amount: 3500,
        dateTime: now,
        paymentMethod: 'UPI',
      );

      await db.addExpense(
        tripId: trip1Id,
        categoryId: 'cat_accom_hotel',
        title: 'Mall Road Stay',
        amount: 5000,
        dateTime: now,
        paymentMethod: 'Credit Card',
      );

      final summary = await db.watchDashboardSummary().first;
      expect(summary.totalTrips, 2);
      expect(summary.activeTrips, 1);
      expect(summary.completedTrips, 1);
      expect(summary.totalTravelExpenses, 8500);
      expect(summary.monthlyTravelExpenses, 8500);
      expect(summary.averageCostPerTrip, 4250);
      expect(summary.recentTransactions.length, 2);
      expect(summary.categoryBreakdown.length, 2);
    });

    test('theme mode and currency preferences persist', () async {
      await db.updateThemeMode('dark');
      await db.updateDefaultCurrency('USD');

      final user = await db.watchPrimaryUser().first;
      expect(user?.themeMode, 'dark');
      expect(user?.defaultCurrency, 'USD');
    });
  });

  group('Phase 1 - UI & Navigation Smoke Test', () {
    testWidgets('renders Home Dashboard, empty states, and bottom nav', (tester) async {
      final db = AppDatabase.forTesting(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
          ],
          child: const TripLedgerApp(),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('TripLedger'), findsOneWidget);
      expect(find.text('Total Travel Spending'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('My Trips'), findsOneWidget);
      expect(find.text('Analytics'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('No Trips Planned Yet'), findsOneWidget);

      // Tap New Trip CTA and verify sheet opens cleanly.
      await tester.tap(find.text('New Trip'));
      await tester.pumpAndSettle();
      expect(find.text('Save Trip'), findsOneWidget);

      // Dismiss sheet cleanly and switch to Profile tab.
      Navigator.of(tester.element(find.text('Save Trip'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Profile & Settings'), findsOneWidget);

      // Switch to My Trips tab and verify empty state.
      await tester.tap(find.text('My Trips'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('No Trips Created Yet'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
