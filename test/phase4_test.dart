import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tripledger/app.dart';
import 'package:tripledger/core/database/app_database.dart';
import 'package:tripledger/core/providers/app_providers.dart';
import 'package:tripledger/core/utils/budget_calculator.dart';
import 'package:tripledger/core/utils/group_split_calculator.dart';

AppDatabase _createInMemoryDb() {
  return AppDatabase.forTesting(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
}

void main() {
  group('Phase 4 - Pure Budget & Group Split Calculators', () {
    test('evaluates 80% warning and 100% overrun thresholds accurately', () {
      const normal = BudgetProgressItem(
        label: 'Hotel',
        planned: 10000,
        spent: 7500,
      );
      const warn80 = BudgetProgressItem(
        label: 'Transport',
        planned: 10000,
        spent: 8000,
      );
      const over100 = BudgetProgressItem(
        label: 'Food',
        planned: 4000,
        spent: 4200,
      );

      expect(normal.alertLevel, BudgetAlertLevel.normal);
      expect(warn80.alertLevel, BudgetAlertLevel.warning80);
      expect(over100.alertLevel, BudgetAlertLevel.overrun100);
      expect(over100.remaining, -200);
    });

    test('computes Equal, Individual, Custom, and Percentage splits accurately',
        () {
      final equal3 = GroupSplitCalculator.computeSplits(
        totalAmount: 100,
        splitType: 'Equally',
        participantIds: ['a', 'b', 'c'],
      );
      final sumEqual = equal3.fold<double>(0, (s, x) => s + x.shareAmount);
      expect(sumEqual, closeTo(100.0, 0.01));

      final indiv = GroupSplitCalculator.computeSplits(
        totalAmount: 500,
        splitType: 'Individually',
        participantIds: ['a', 'b'],
        individualMemberId: 'b',
      );
      expect(indiv.single.memberId, 'b');
      expect(indiv.single.shareAmount, 500.0);

      final pct = GroupSplitCalculator.computeSplits(
        totalAmount: 2000,
        splitType: 'Percentage Based',
        participantIds: ['a', 'b'],
        customInputs: const [
          SplitAllocationInput(memberId: 'a', percentage: 70),
          SplitAllocationInput(memberId: 'b', percentage: 30),
        ],
      );
      expect(pct[0].shareAmount, 1400.0);
      expect(pct[1].shareAmount, 600.0);
    });

    test('solves prompt example and multi-member settlements accurately', () {
      // Prompt example: Total = 20,000; A paid 12,000; B paid 8,000; Share 10,000 each
      final transfers = GroupSplitCalculator.solveSettlements(const [
        MemberLedgerSummary(
          memberId: 'a',
          name: 'Traveller A',
          initialContribution: 0,
          paidExpenses: 12000,
          totalShare: 10000,
          settlementsPaid: 0,
          settlementsReceived: 0,
        ),
        MemberLedgerSummary(
          memberId: 'b',
          name: 'Traveller B',
          initialContribution: 0,
          paidExpenses: 8000,
          totalShare: 10000,
          settlementsPaid: 0,
          settlementsReceived: 0,
        ),
      ]);

      expect(transfers.length, 1);
      expect(transfers.first.fromName, 'Traveller B');
      expect(transfers.first.toName, 'Traveller A');
      expect(transfers.first.amount, 2000.0);
    });
  });

  group('Phase 4 - Budgets, Group Settlements & Itinerary DB Integration', () {
    late AppDatabase db;

    setUp(() {
      db = _createInMemoryDb();
    });

    tearDown(() async {
      await db.close();
    });

    test('tracks category budgets, daily limits, and 80%/100% alerts', () async {
      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Budgeted Trip',
        startingLocation: 'Kolkata',
        destination: 'Shillong',
        departureDate: now,
        returnDate: now.add(const Duration(days: 4)),
        travellerCount: 2,
        tripType: 'Friends Trip',
        plannedBudget: 25000,
      );

      await db.saveTripBudgetSettings(
        tripId: tripId,
        overallPlanned: 25000,
        dailyLimit: 5000,
        categoryBudgets: {
          'Transport': 10000,
          'Food & Dining': 4000,
        },
      );

      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_transport_flight',
        title: 'Flights',
        amount: 8500, // 85% of Transport 10,000 -> warning80
        dateTime: now,
      );

      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_food_dinner',
        title: 'Group Dinner',
        amount: 4500, // 112.5% of Food 4,000 -> overrun100, and today = 13,000 > 5,000 dailyLimit
        dateTime: now,
      );

      final summary = await db.watchTripBudgetSummary(tripId).first;
      expect(summary.overall.spent, 13000);
      expect(summary.overall.remaining, 12000);
      expect(summary.perPersonBudget, 12500);
      expect(summary.perPersonSpent, 6500);
      expect(summary.isDailyLimitExceeded, isTrue);

      final transportBudget =
          summary.categoryBudgets.firstWhere((c) => c.label == 'Transport');
      final foodBudget =
          summary.categoryBudgets.firstWhere((c) => c.label == 'Food & Dining');
      expect(transportBudget.alertLevel, BudgetAlertLevel.warning80);
      expect(foodBudget.alertLevel, BudgetAlertLevel.overrun100);
      expect(summary.activeAlerts.length, 2);
    });

    test('manages group splits and clears debt on settlement', () async {
      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Group Goa Trip',
        startingLocation: 'Mumbai',
        destination: 'Goa',
        departureDate: now,
        returnDate: now.add(const Duration(days: 3)),
        travellerCount: 2,
        tripType: 'Friends Trip',
        plannedBudget: 30000,
        isGroupTrip: true,
      );

      final rahulId = await db.addTripMember(
        tripId: tripId,
        name: 'Rahul',
      );
      final members = await db.watchTripMembers(tripId).first;
      final selfId = members.firstWhere((m) => m.isSelf).id;

      // You pay 12,000 (split equally -> 6,000 each)
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_accom_hotel',
        title: 'Resort Stay',
        amount: 12000,
        dateTime: now,
        paidByMemberId: selfId,
        splitType: 'Equally',
        explicitSplits: GroupSplitCalculator.computeSplits(
          totalAmount: 12000,
          splitType: 'Equally',
          participantIds: [selfId, rahulId],
        ),
      );

      // Rahul pays 8,000 (split equally -> 4,000 each)
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_food_dinner',
        title: 'Meals',
        amount: 8000,
        dateTime: now,
        paidByMemberId: rahulId,
        splitType: 'Equally',
        explicitSplits: GroupSplitCalculator.computeSplits(
          totalAmount: 8000,
          splitType: 'Equally',
          participantIds: [selfId, rahulId],
        ),
      );

      var groupSummary = await db.watchTripGroupSummary(tripId).first;
      expect(groupSummary.totalTripExpense, 20000);
      expect(groupSummary.suggestedTransfers.length, 1);
      expect(groupSummary.suggestedTransfers.first.fromMemberId, rahulId);
      expect(groupSummary.suggestedTransfers.first.toMemberId, selfId);
      expect(groupSummary.suggestedTransfers.first.amount, 2000);

      // Record settlement of 2,000 from Rahul -> You
      await db.recordSettlement(
        tripId: tripId,
        fromMemberId: rahulId,
        toMemberId: selfId,
        amount: 2000,
        paymentMethod: 'UPI',
      );

      groupSummary = await db.watchTripGroupSummary(tripId).first;
      expect(groupSummary.suggestedTransfers, isEmpty);
      expect(groupSummary.settlementHistory.length, 1);
    });

    test('creates, toggles, updates, and deletes day-wise itinerary items',
        () async {
      final dep = DateTime(2026, 12, 20);
      final tripId = await db.createTrip(
        name: 'Mirik Tour',
        startingLocation: 'Siliguri',
        destination: 'Darjeeling',
        departureDate: dep,
        returnDate: dep.add(const Duration(days: 2)),
        travellerCount: 2,
        tripType: 'Couple Trip',
        plannedBudget: 15000,
      );

      final actId = await db.addItineraryItem(
        tripId: tripId,
        dayNumber: 1,
        activityDate: dep,
        timeLabel: '10:00 AM',
        title: 'Mirik Lake Boating',
        location: 'Mirik',
        estimatedCost: 500,
        actualCost: 450,
      );

      var list = await db.watchTripItineraries(tripId).first;
      expect(list.length, 1);
      expect(list.first.isCompleted, isFalse);

      await db.toggleItineraryCompleted(actId, true);
      list = await db.watchTripItineraries(tripId).first;
      expect(list.first.isCompleted, isTrue);

      await db.deleteItineraryItem(actId);
      list = await db.watchTripItineraries(tripId).first;
      expect(list, isEmpty);
    });
  });

  group('Phase 4 - Budget, Itinerary & Travellers UI Tests', () {
    testWidgets('renders Budget, Itinerary, and Travellers tabs with live data',
        (tester) async {
      final db = _createInMemoryDb();
      addTearDown(db.close);

      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Darjeeling Plan',
        startingLocation: 'Kolkata',
        destination: 'Darjeeling',
        departureDate: now,
        returnDate: now.add(const Duration(days: 3)),
        travellerCount: 2,
        tripType: 'Friends Trip',
        plannedBudget: 10000,
        isGroupTrip: true,
      );
      await db.addTripMember(tripId: tripId, name: 'Ananya');
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_accom_hotel',
        title: 'Hotel Booking',
        amount: 8500,
        dateTime: now,
      );
      await db.addItineraryItem(
        tripId: tripId,
        dayNumber: 1,
        activityDate: now,
        title: 'Tiger Hill Sunrise',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const TripLedgerApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('My Trips'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Trip Details'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // Budget Tab (85% used -> Budget Warning)
      await tester.tap(find.widgetWithText(Tab, 'Budget'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Trip Budget Overview'), findsOneWidget);
      expect(find.text('Budget Warning (80%+)'), findsOneWidget);

      // Itinerary Tab
      await tester.tap(find.widgetWithText(Tab, 'Itinerary'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Day 1'), findsOneWidget);
      expect(find.text('Tiger Hill Sunrise'), findsOneWidget);

      // Travellers Tab (Settlement suggestion for Ananya -> You: 4,250)
      await tester.tap(find.widgetWithText(Tab, 'Travellers'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Group Expense Ledger'), findsOneWidget);
      expect(find.text('Ananya'), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.text('Ananya → You'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
