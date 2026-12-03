import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tripledger/app.dart';
import 'package:tripledger/core/database/app_database.dart';
import 'package:tripledger/core/l10n/app_localizations.dart';
import 'package:tripledger/core/providers/app_providers.dart';
import 'package:tripledger/core/services/app_lock_service.dart';

AppDatabase _createInMemoryDb() {
  return AppDatabase.forTesting(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 6 - Localization & AppLockService Unit Tests', () {
    test('AppLocalizations resolves en, bn, hi and falls back to en', () {
      const en = AppLocalizations(Locale('en'));
      const bn = AppLocalizations(Locale('bn'));
      const hi = AppLocalizations(Locale('hi'));
      const frFallback = AppLocalizations(Locale('fr'));

      expect(en.t('nav_home'), 'Home');
      expect(bn.t('nav_home'), 'হোম');
      expect(hi.t('nav_home'), 'होम');
      expect(frFallback.t('nav_home'), 'Home');

      expect(bn.t('nav_profile'), 'প্রোফাইল');
      expect(hi.t('nav_profile'), 'प्रोफ़ाइल');
    });

    test('AppLockService sets, verifies, rejects, and clears 4-digit PIN',
        () async {
      SharedPreferences.setMockInitialValues({});
      final lockService = AppLockService();

      expect(await lockService.hasPinConfigured(), isFalse);
      expect(
        () => lockService.setPin('12'),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => lockService.setPin('abcd'),
        throwsA(isA<ArgumentError>()),
      );

      await lockService.setPin('4321');
      expect(await lockService.hasPinConfigured(), isTrue);
      expect(await lockService.verifyPin('4321'), isTrue);
      expect(await lockService.verifyPin('0000'), isFalse);

      await lockService.clearPin();
      expect(await lockService.hasPinConfigured(), isFalse);
      expect(await lockService.verifyPin('4321'), isFalse);
    });
  });

  group('Phase 6 - Profile, Alerts & Backup/Restore DB Tests', () {
    late AppDatabase db;

    setUp(() {
      db = _createInMemoryDb();
    });

    tearDown(() async {
      await db.close();
    });

    test('updates user profile, language, alerts, and lock preferences',
        () async {
      await db.updateUserProfile(
        name: 'Sayan',
        email: 'sayan@tripledger.app',
        photoPath: '/local/avatar.jpg',
      );
      await db.updatePreferredLanguage('bn');
      await db.updateBudgetAlertsEnabled(false);
      await db.updateAppLockEnabled(true);

      var user = await db.watchPrimaryUser().first;
      expect(user?.name, 'Sayan');
      expect(user?.email, 'sayan@tripledger.app');
      expect(user?.photoPath, '/local/avatar.jpg');
      expect(user?.preferredLanguage, 'bn');
      expect(user?.budgetAlertsEnabled, isFalse);
      expect(user?.appLockEnabled, isTrue);

      await db.updateUserProfile(
        name: 'Sayan Chatterjee',
        clearPhoto: true,
      );
      user = await db.watchPrimaryUser().first;
      expect(user?.name, 'Sayan Chatterjee');
      expect(user?.photoPath, isNull);
    });

    test('triggers deduplicated 80% & 100% budget alerts on add/update expense',
        () async {
      final now = DateTime(2026, 11, 20, 10, 0);
      final tripId = await db.createTrip(
        name: 'Goa Budget Trip',
        startingLocation: 'Pune',
        destination: 'Goa',
        departureDate: now,
        returnDate: now.add(const Duration(days: 3)),
        travellerCount: 2,
        tripType: 'Friends Trip',
        plannedBudget: 10000,
      );

      // 85% crosses 80% warning
      final expenseId = await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_accom_hotel',
        title: 'Beach Resort',
        amount: 8500,
        dateTime: now,
      );

      var alerts = await db.watchNotifications().first;
      expect(alerts.length, 1);
      expect(alerts.single.severity, 'warning');
      expect(alerts.single.title, contains('80% Budget Warning'));
      expect(await db.watchUnreadNotificationCount().first, 1);

      // Updating expense to 105% adds danger alert without duplicating warning
      await db.updateExpense(
        expenseId: expenseId,
        tripId: tripId,
        categoryId: 'cat_accom_hotel',
        title: 'Beach Resort Suite',
        amount: 10500,
        dateTime: now,
      );

      alerts = await db.watchNotifications().first;
      expect(alerts.length, 2);
      expect(alerts.any((n) => n.severity == 'danger'), isTrue);

      await db.markAllNotificationsRead();
      expect(await db.watchUnreadNotificationCount().first, 0);

      await db.clearAllNotifications();
      expect(await db.watchNotifications().first, isEmpty);
    });

    test('exports full JSON backup, clears trip data, and restores cleanly',
        () async {
      final now = DateTime(2026, 11, 15, 9, 0);
      final tripId = await db.createTrip(
        name: 'Backup Roundtrip',
        startingLocation: 'Kolkata',
        destination: 'Puri',
        departureDate: now,
        returnDate: now.add(const Duration(days: 2)),
        travellerCount: 2,
        tripType: 'Family Trip',
        plannedBudget: 12000,
      );
      await db.createVehicle(
        name: 'Honda City',
        vehicleType: 'Car',
        fuelType: 'Petrol',
        mileage: 16.5,
      );
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_food_dinner',
        title: 'Seafood Dinner',
        amount: 2400,
        dateTime: now,
      );

      final backupJson = await db.exportFullBackupJson();
      expect(backupJson, contains('Backup Roundtrip'));
      expect(backupJson, contains('Honda City'));

      await db.clearAllTripData();
      expect(await db.watchAllTripsWithSpent().first, isEmpty);
      expect(await db.watchVehicles().first, isEmpty);

      // Restoring invalid JSON fails safely
      expect(
        () => db.restoreFromBackupJson('{"app": "WrongApp", "tables": {}}'),
        throwsA(isA<FormatException>()),
      );

      await db.restoreFromBackupJson(backupJson);
      final restoredTrips = await db.watchAllTripsWithSpent().first;
      final restoredVehicles = await db.watchVehicles().first;
      expect(restoredTrips.length, 1);
      expect(restoredTrips.single.trip.name, 'Backup Roundtrip');
      expect(restoredTrips.single.actualSpent, 2400);
      expect(restoredVehicles.single.name, 'Honda City');
    });
  });

  group('Phase 6 - Localization, Notifications & AppLockGate Widget Tests',
      () {
    testWidgets('live language switch updates Bottom Nav & Profile labels',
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

      expect(find.text('Home'), findsOneWidget);
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Profile & Settings'), findsOneWidget);

      await db.updatePreferredLanguage('bn');
      await tester.pumpAndSettle();

      expect(find.text('হোম'), findsOneWidget);
      expect(find.text('প্রোফাইল'), findsOneWidget);
      expect(find.text('প্রোফাইল ও সেটিংস'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('header notification bell opens alert sheet and marks read',
        (tester) async {
      final db = _createInMemoryDb();
      addTearDown(db.close);

      final now = DateTime.now();
      final tripId = await db.createTrip(
        name: 'Notification Trip',
        startingLocation: 'Delhi',
        destination: 'Jaipur',
        departureDate: now,
        returnDate: now.add(const Duration(days: 2)),
        travellerCount: 1,
        tripType: 'Solo Trip',
        plannedBudget: 5000,
      );
      await db.addExpense(
        tripId: tripId,
        categoryId: 'cat_accom_hotel',
        title: 'Palace Stay',
        amount: 4500,
        dateTime: now,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const TripLedgerApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.text('1'), findsWidgets);
      await tester.tap(find.byIcon(Icons.notifications_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Notifications & Alerts'), findsOneWidget);
      expect(find.textContaining('80% Budget Warning'), findsOneWidget);

      await tester.tap(find.text('Mark All Read'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Mark All Read'), findsNothing);

      Navigator.of(tester.element(find.text('Notifications & Alerts'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('AppLockGate blocks when enabled and unlocks on valid PIN',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final lockService = AppLockService();
      await lockService.setPin('4321');

      final db = _createInMemoryDb();
      addTearDown(db.close);
      await db.updateAppLockEnabled(true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            appLockServiceProvider.overrideWithValue(lockService),
          ],
          child: const TripLedgerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Gate is blocking access
      expect(find.text('Enter 4-digit PIN'), findsOneWidget);
      expect(find.text('Total Travel Spending'), findsNothing);
      expect(find.text('Home'), findsNothing);

      // Incorrect PIN fails
      await tester.enterText(find.byType(TextField), '0000');
      await tester.tap(find.widgetWithText(FilledButton, 'Unlock TripLedger'));
      await tester.pumpAndSettle();
      expect(find.text('Incorrect PIN. Please try again.'), findsOneWidget);

      // Correct PIN unlocks dashboard
      await tester.enterText(find.byType(TextField), '4321');
      await tester.tap(find.widgetWithText(FilledButton, 'Unlock TripLedger'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Total Travel Spending'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
