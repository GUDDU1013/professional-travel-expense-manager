import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tripledger/app.dart';
import 'package:tripledger/core/database/app_database.dart';
import 'package:tripledger/core/providers/app_providers.dart';

AppDatabase _createInMemoryDb() {
  return AppDatabase.forTesting(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
}

void main() {
  group('Phase 2 - Trip Management (Multiple Destinations, Edit, Delete)', () {
    late AppDatabase db;

    setUp(() {
      db = _createInMemoryDb();
    });

    tearDown(() async {
      await db.close();
    });

    test('creates trip with multiple destinations and updates/deletes cleanly',
        () async {
      final dep = DateTime(2026, 12, 10);
      final ret = DateTime(2026, 12, 14);

      final tripId = await db.createTrip(
        name: 'North Bengal Tour',
        startingLocation: 'Kolkata',
        destination: 'Darjeeling',
        additionalDestinations: ['Siliguri', 'Mirik'],
        departureDate: dep,
        returnDate: ret,
        travellerCount: 4,
        tripType: 'Family Trip',
        plannedBudget: 40000,
        status: 'Planning',
      );

      var tripItem = await db.watchTripById(tripId).first;
      expect(tripItem, isNotNull);
      expect(tripItem!.additionalDestinations, ['Siliguri', 'Mirik']);
      expect(tripItem.routeSummary, 'Kolkata → Siliguri → Mirik → Darjeeling');
      expect(tripItem.durationDays, 5);

      await db.updateTrip(
        tripId: tripId,
        name: 'North Bengal Grand Tour',
        startingLocation: 'Howrah',
        destination: 'Kalimpong',
        additionalDestinations: ['Siliguri', 'Darjeeling'],
        departureDate: dep,
        returnDate: ret,
        travellerCount: 5,
        tripType: 'Road Trip',
        plannedBudget: 50000,
        status: 'Ongoing',
      );

      tripItem = await db.watchTripById(tripId).first;
      expect(tripItem!.trip.name, 'North Bengal Grand Tour');
      expect(
          tripItem.routeSummary, 'Howrah → Siliguri → Darjeeling → Kalimpong');
      expect(tripItem.trip.plannedBudget, 50000);
      expect(tripItem.trip.status, 'Ongoing');

      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_transport_fuel',
        title: 'Fuel Refill',
        amount: 4000,
        dateTime: dep,
      );

      var summary = await db.watchDashboardSummary().first;
      expect(summary.totalTrips, 1);
      expect(summary.totalTravelExpenses, 4000);

      await db.deleteTrip(tripId);
      tripItem = await db.watchTripById(tripId).first;
      expect(tripItem, isNull);

      summary = await db.watchDashboardSummary().first;
      expect(summary.totalTrips, 0);
      expect(summary.totalTravelExpenses, 0);
    });
  });

  group('Phase 2 - Expense Management, Multi-Currency & Duplicate Guard', () {
    late AppDatabase db;

    setUp(() {
      db = _createInMemoryDb();
    });

    tearDown(() async {
      await db.close();
    });

    test('converts foreign currency expenses and supports edit & delete',
        () async {
      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Thailand Trip',
        startingLocation: 'Kolkata',
        destination: 'Bangkok',
        departureDate: now,
        returnDate: now.add(const Duration(days: 5)),
        travellerCount: 2,
        tripType: 'International Trip',
        plannedBudget: 80000,
        currencyCode: 'INR',
      );

      // 100 USD at manual rate 85.0 -> 8,500 INR
      final expId = await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_accom_hotel',
        title: 'Bangkok Hotel Deposit',
        amount: 100,
        dateTime: now,
        originalCurrency: 'USD',
        exchangeRate: 85.0,
      );

      var tripExpenses = await db.watchExpensesForTrip(tripId).first;
      expect(tripExpenses.length, 1);
      expect(tripExpenses.first.expense.originalAmount, 100);
      expect(tripExpenses.first.expense.originalCurrency, 'USD');
      expect(tripExpenses.first.expense.amount, 8500);

      // Update expense amount & title
      await db.updateExpense(
        expenseId: expId,
        tripId: tripId,
        categoryId: 'cat_accom_hotel',
        title: 'Bangkok Hotel Full Stay',
        amount: 200,
        dateTime: now,
        originalCurrency: 'USD',
        exchangeRate: 85.0,
      );

      tripExpenses = await db.watchExpensesForTrip(tripId).first;
      expect(tripExpenses.first.expense.title, 'Bangkok Hotel Full Stay');
      expect(tripExpenses.first.expense.amount, 17000);

      final tripItem = await db.watchTripById(tripId).first;
      expect(tripItem!.perPersonAverage, 8500);

      await db.deleteExpense(expId);
      tripExpenses = await db.watchExpensesForTrip(tripId).first;
      expect(tripExpenses, isEmpty);
    });

    test('prevents accidental duplicate transactions unless confirmed',
        () async {
      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Puri Trip',
        startingLocation: 'Kolkata',
        destination: 'Puri',
        departureDate: now,
        returnDate: now.add(const Duration(days: 2)),
        travellerCount: 2,
        tripType: 'Family Trip',
        plannedBudget: 15000,
      );

      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_food_lunch',
        title: 'Sea Beach Lunch',
        amount: 850,
        dateTime: now,
      );

      await expectLater(
        () => db.addExpense(
          tripId: tripId,
          categoryId: 'cat_food_lunch',
          title: 'Sea Beach Lunch',
          amount: 850,
          dateTime: now.add(const Duration(seconds: 20)),
        ),
        throwsA(isA<DuplicateExpenseException>()),
      );

      // Explicit confirmation allows duplicate entry
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_food_lunch',
        title: 'Sea Beach Lunch',
        amount: 850,
        dateTime: now.add(const Duration(seconds: 20)),
        allowDuplicate: true,
      );

      final list = await db.watchExpensesForTrip(tripId).first;
      expect(list.length, 2);
    });

    test('converts cross-currency trips on dashboard summary', () async {
      final now = DateTime.now();
      final usdTripId = await db.createTrip(
        name: 'US Business Trip',
        startingLocation: 'Delhi',
        destination: 'New York',
        departureDate: now,
        returnDate: now.add(const Duration(days: 4)),
        travellerCount: 1,
        tripType: 'Business Trip',
        plannedBudget: 2000,
        currencyCode: 'USD',
      );

      await db.upsertCurrencyRate('USD', 85.0);
      await db.addExpense(
        tripId: usdTripId,
        categoryId: 'cat_transport_flight',
        title: 'Airport Cab',
        amount: 50,
        dateTime: now,
        originalCurrency: 'USD',
        exchangeRate: 1.0,
      );

      final summary = await db.watchDashboardSummary().first;
      expect(summary.currencyCode, 'INR');
      expect(summary.totalTravelExpenses, 4250);
    });
  });

  group('Phase 2 - Custom Category Management', () {
    late AppDatabase db;

    setUp(() {
      db = _createInMemoryDb();
    });

    tearDown(() async {
      await db.close();
    });

    test('creates, updates, and deletes custom categories safely', () async {
      final customId = await db.createCustomCategory(
        parentGroup: 'Sightseeing',
        name: 'Trekking Permit',
        iconKey: 'hiking',
        colorHex: 0xFF10B981,
      );

      var categories = await db.watchAllCategories().first;
      expect(categories.any((c) => c.id == customId && c.isCustom), isTrue);

      await db.updateCustomCategory(
        id: customId,
        parentGroup: 'Sightseeing',
        name: 'Forest Permit',
        iconKey: 'park',
        colorHex: 0xFF0D9488,
      );

      categories = await db.watchAllCategories().first;
      final updated = categories.firstWhere((c) => c.id == customId);
      expect(updated.name, 'Forest Permit');

      // Default categories cannot be deleted
      await db.deleteCustomCategory('cat_transport_fuel');
      categories = await db.watchAllCategories().first;
      expect(categories.any((c) => c.id == 'cat_transport_fuel'), isTrue);

      // Custom category can be deleted cleanly
      await db.deleteCustomCategory(customId);
      categories = await db.watchAllCategories().first;
      expect(categories.any((c) => c.id == customId), isFalse);
    });
  });

  group('Phase 2 - Trip Details & Category Manager UI Tests', () {
    testWidgets('navigates to 7-tab Trip Details and filters expenses',
        (tester) async {
      final db = _createInMemoryDb();
      addTearDown(db.close);

      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Goa Road Trip',
        startingLocation: 'Pune',
        destination: 'Goa',
        additionalDestinations: ['Kolhapur'],
        departureDate: now,
        returnDate: now.add(const Duration(days: 3)),
        travellerCount: 3,
        tripType: 'Road Trip',
        plannedBudget: 30000,
        status: 'Ongoing',
      );
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_transport_fuel',
        title: 'Shell Petrol',
        amount: 2500,
        dateTime: now,
      );
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_food_dinner',
        title: 'Beach Shack Dinner',
        amount: 1800,
        dateTime: now,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const TripLedgerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open My Trips and tap the Goa Road Trip card
      await tester.tap(find.text('My Trips'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Goa Road Trip'), findsOneWidget);

      await tester.tap(find.text('Trip Details'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // Verify 7-tab Trip Details Screen
      expect(find.widgetWithText(Tab, 'Overview'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Expenses'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Transport'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Budget'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Itinerary'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Travellers'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Reports'), findsOneWidget);
      expect(find.text('Pune → Kolhapur → Goa'), findsOneWidget);

      // Switch to Expenses tab and verify both expenses appear
      await tester.tap(find.text('Expenses'));
      await tester.pumpAndSettle();
      expect(find.text('Shell Petrol'), findsOneWidget);
      expect(find.text('Beach Shack Dinner'), findsOneWidget);

      // Filter by search query
      await tester.enterText(find.byType(TextField), 'Shell');
      await tester.pumpAndSettle();
      expect(find.text('Shell Petrol'), findsOneWidget);
      expect(find.text('Beach Shack Dinner'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('opens Category Manager from Profile and creates custom category',
        (tester) async {
      final db = _createInMemoryDb();
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const TripLedgerApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Expense Categories'));
      await tester.pumpAndSettle();
      expect(find.text('Expense Categories'), findsOneWidget);

      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      expect(find.text('New Custom Category'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Category Name *'),
        'EV Charging',
      );
      await tester.tap(find.text('Create'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('EV Charging'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
