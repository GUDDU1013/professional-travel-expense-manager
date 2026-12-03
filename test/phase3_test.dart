import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tripledger/app.dart';
import 'package:tripledger/core/database/app_database.dart';
import 'package:tripledger/core/providers/app_providers.dart';
import 'package:tripledger/core/utils/transport_calculator.dart';

AppDatabase _createInMemoryDb() {
  return AppDatabase.forTesting(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
}

void main() {
  group('Phase 3 - Pure Fuel & Fare Calculators', () {
    test('calculates fuel required, estimated cost, and variance accurately', () {
      final result = TransportCalculator.calculateFuel(
        distanceKm: 360,
        mileageKmPerLitre: 18,
        fuelPricePerLitre: 105,
        actualFuelLitres: 22,
        actualFuelCost: 2310,
      );

      expect(result.fuelRequiredLitres, 20.0);
      expect(result.estimatedFuelCost, 2100.0);
      expect(result.litreVariance, 2.0);
      expect(result.costVariance, 210.0);
    });

    test('guards zero or negative mileage and odometer readings', () {
      final zeroMileage = TransportCalculator.calculateFuel(
        distanceKm: 200,
        mileageKmPerLitre: 0,
        fuelPricePerLitre: 100,
      );
      expect(zeroMileage.fuelRequiredLitres, 0.0);
      expect(zeroMileage.estimatedFuelCost, 0.0);

      expect(TransportCalculator.odometerDistance(10500, 10750), 250.0);
      expect(TransportCalculator.odometerDistance(10500, 10400), 0.0);
    });

    test('calculates public transport total fare with booking charges', () {
      final fare = TransportCalculator.calculatePublicFare(
        perPersonFare: 650,
        passengerCount: 3,
        bookingCharges: 45,
      );
      expect(fare, 1995.0);
    });
  });

  group('Phase 3 - Vehicles, Fuel, Tolls, Annual Pass & Mixed Transport DB', () {
    late AppDatabase db;

    setUp(() {
      db = _createInMemoryDb();
    });

    tearDown(() async {
      await db.close();
    });

    test('manages vehicles and switches default vehicle cleanly', () async {
      final v1 = await db.createVehicle(
        name: 'Swift Dzire',
        vehicleType: 'Car',
        fuelType: 'Petrol',
        mileage: 20.5,
        registrationNumber: 'WB02AB1234',
        tankCapacity: 37,
        isDefault: true,
      );

      final v2 = await db.createVehicle(
        name: 'Himalayan 450',
        vehicleType: 'Bike',
        fuelType: 'Petrol',
        mileage: 30,
        isDefault: true,
      );

      final list = await db.watchVehicles().first;
      expect(list.length, 2);
      final first = list.firstWhere((v) => v.id == v1);
      final second = list.firstWhere((v) => v.id == v2);
      expect(first.isDefault, isFalse);
      expect(second.isDefault, isTrue);

      await db.deleteVehicle(v1);
      final afterDelete = await db.watchVehicles().first;
      expect(afterDelete.length, 1);
    });

    test('combines mixed transport, multi-refill fuel, tolls, and annual pass into trip totals',
        () async {
      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Darjeeling Mixed Tour',
        startingLocation: 'Home',
        destination: 'Darjeeling',
        additionalDestinations: ['Howrah', 'New Jalpaiguri', 'Siliguri'],
        departureDate: now,
        returnDate: now.add(const Duration(days: 5)),
        travellerCount: 2,
        tripType: 'Road Trip',
        plannedBudget: 35000,
      );

      final carId = await db.createVehicle(
        name: 'Creta',
        vehicleType: 'SUV',
        fuelType: 'Diesel',
        mileage: 16,
        isDefault: true,
      );

      // 1. Auto: Home -> Howrah (150)
      final autoId = await db.addTransportLeg(
        tripId: tripId,
        mode: 'public',
        category: 'Auto',
        fromLocation: 'Home',
        toLocation: 'Howrah Station',
        travelDate: now,
        totalFare: 150,
        paymentMethod: 'Cash',
      );

      // 2. Train: Howrah -> NJP (2 * 800 + 40 = 1640)
      await db.addTransportLeg(
        tripId: tripId,
        mode: 'public',
        category: 'Train',
        fromLocation: 'Howrah',
        toLocation: 'New Jalpaiguri',
        travelDate: now,
        ticketCount: 2,
        passengerCount: 2,
        perPersonFare: 800,
        bookingCharges: 40,
        totalFare: 1640,
        bookingId: 'PNR12345',
      );

      // 3. Cab: NJP -> Siliguri (350)
      await db.addTransportLeg(
        tripId: tripId,
        mode: 'public',
        category: 'Cab',
        fromLocation: 'NJP',
        toLocation: 'Siliguri',
        travelDate: now,
        totalFare: 350,
      );

      // 4. Private Car Leg with Odometer 12000 -> 12080 (80 km) + Parking 100
      await db.addTransportLeg(
        tripId: tripId,
        mode: 'private',
        category: 'Parking',
        vehicleId: carId,
        fromLocation: 'Siliguri',
        toLocation: 'Darjeeling',
        travelDate: now,
        startOdometer: 12000,
        endOdometer: 12080,
        totalFare: 100,
      );

      // 5. Two Fuel Refills (10L * 95 = 950, 15L * 96 = 1440)
      final fuel1Id = await db.addFuelEntry(
        tripId: tripId,
        vehicleId: carId,
        occurredAt: now,
        quantityLitres: 10,
        pricePerLitre: 95,
        fuelStation: 'IndianOil',
      );
      await db.addFuelEntry(
        tripId: tripId,
        vehicleId: carId,
        occurredAt: now,
        quantityLitres: 15,
        pricePerLitre: 96,
        fuelStation: 'HP Pump',
      );

      // 6. Tolls (Regular 120 + Annual Pass Eligible 0 + Annual Pass Non-Eligible 85)
      final passId = await db.createAnnualTollPass(
        passName: 'NHAI Pass 2026',
        purchaseCost: 3000,
        validFrom: now.subtract(const Duration(days: 10)),
        validTo: now.add(const Duration(days: 355)),
      );
      await db.allocateAnnualPassToTrip(
        passId: passId,
        tripId: tripId,
        allocatedAmount: 500,
      );
      await db.addTollEntry(
        tripId: tripId,
        vehicleId: carId,
        plazaName: 'Dankuni Plaza',
        amount: 120,
        occurredAt: now,
        paymentMode: 'FASTag',
        tollPassType: 'Regular',
      );
      await db.addTollEntry(
        tripId: tripId,
        vehicleId: carId,
        annualPassId: passId,
        plazaName: 'NH-27 Eligible Plaza',
        amount: 0,
        occurredAt: now,
        paymentMode: 'Annual Pass',
        tollPassType: 'Annual Pass',
        isEligibleForAnnualPass: true,
      );
      await db.addTollEntry(
        tripId: tripId,
        vehicleId: carId,
        annualPassId: passId,
        plazaName: 'State Highway Plaza',
        amount: 85,
        occurredAt: now,
        paymentMode: 'FASTag',
        tollPassType: 'Annual Pass',
        isEligibleForAnnualPass: false,
      );

      var summary = await db.watchTripTransportSummary(tripId).first;
      // Legs: 150 + 1640 + 350 + 100 = 2240
      // Fuel: 950 + 1440 = 2390 (25 L)
      // Tolls: 120 + 0 + 85 = 205
      // Annual Pass Allocation: 500
      // Total = 5335
      expect(summary.totalLegsCost, 2240);
      expect(summary.totalFuelCost, 2390);
      expect(summary.totalFuelLitres, 25);
      expect(summary.totalTollCost, 205);
      expect(summary.totalAnnualPassAllocated, 500);
      expect(summary.totalTransportCost, 5335);
      expect(summary.odometerDistanceKm, 80);
      expect(summary.eligibleTollCount, 1);
      expect(summary.eligibleTollAmount, 0);
      expect(summary.nonEligibleTollCount, 1);
      expect(summary.nonEligibleTollAmount, 85);

      // Verify Trip actualSpent & Dashboard sync
      final tripDetail = await db.watchTripById(tripId).first;
      expect(tripDetail!.actualSpent, 5335);

      // Verify deleting fuel1 & auto leg removes linked expenses cleanly
      await db.deleteFuelEntry(fuel1Id);
      await db.deleteTransportLeg(autoId);

      summary = await db.watchTripTransportSummary(tripId).first;
      expect(summary.totalTransportCost, 5335 - 950 - 150);
      final updatedTrip = await db.watchTripById(tripId).first;
      expect(updatedTrip!.actualSpent, 5335 - 950 - 150);
    });
  });

  group('Phase 3 - Transport & Vehicles UI Tests', () {
    testWidgets('renders Trip Transport tab and opens Vehicles Garage',
        (tester) async {
      final db = _createInMemoryDb();
      addTearDown(db.close);

      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Highway Drive',
        startingLocation: 'Kolkata',
        destination: 'Digha',
        departureDate: now,
        returnDate: now.add(const Duration(days: 2)),
        travellerCount: 2,
        tripType: 'Road Trip',
        plannedBudget: 12000,
      );
      await db.addFuelEntry(
        tripId: tripId,
        occurredAt: now,
        quantityLitres: 12,
        pricePerLitre: 105,
        fuelStation: 'BPCL',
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

      await tester.tap(find.widgetWithText(Tab, 'Transport'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Total Transport Cost'), findsOneWidget);
      expect(find.text('Fuel Calculator & Refill Tracker'), findsOneWidget);

      await tester.tap(find.text('My Vehicles'));
      await tester.pumpAndSettle();
      expect(find.text('No Vehicles Added Yet'), findsOneWidget);

      // Pop back to Transport tab and scroll down to Mixed Transport Timeline
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(find.text('Fuel: BPCL'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
