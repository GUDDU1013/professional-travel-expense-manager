import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../services/app_lock_service.dart';
import '../services/future_services.dart';

/// Singleton Drift SQLite database provider.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Offline-first future-ready service providers.
final authGatewayProvider = Provider<AuthGateway>((ref) => LocalOfflineAuthGateway());
final cloudSyncEngineProvider = Provider<CloudSyncEngine>((ref) => OfflineFirstCloudSyncEngine());
final ocrReceiptParserProvider = Provider<OcrReceiptParser>((ref) => StubOcrReceiptParser());
final entitlementServiceProvider = Provider<SubscriptionEntitlementService>(
  (ref) => LocalFreeEntitlementService(),
);

/// Reactive primary user profile stream.
final primaryUserProvider = StreamProvider<User?>((ref) {
  return ref.watch(appDatabaseProvider).watchPrimaryUser();
});

/// App lock service provider.
final appLockServiceProvider = Provider<AppLockService>((ref) => AppLockService());

/// Session-level unlock state (true once unlocked or if App Lock is disabled).
final sessionUnlockedProvider = StateProvider<bool>((ref) => false);

/// Reactive Locale backed by SQLite user preferences (en / bn / hi).
final appLocaleProvider = Provider<Locale>((ref) {
  final userAsync = ref.watch(primaryUserProvider);
  final code = userAsync.valueOrNull?.preferredLanguage ?? 'en';
  if (['en', 'bn', 'hi'].contains(code)) return Locale(code);
  return const Locale('en');
});

/// Reactive ThemeMode backed by SQLite user preferences.
final themeModeProvider = Provider<ThemeMode>((ref) {
  final userAsync = ref.watch(primaryUserProvider);
  final mode = userAsync.valueOrNull?.themeMode ?? 'system';
  return switch (mode) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
});

/// Reactive dashboard summary stream.
final dashboardSummaryProvider = StreamProvider<DashboardSummary>((ref) {
  return ref.watch(appDatabaseProvider).watchDashboardSummary();
});

/// Reactive all-trips stream.
final allTripsProvider = StreamProvider<List<TripWithSpent>>((ref) {
  return ref.watch(appDatabaseProvider).watchAllTripsWithSpent();
});

/// Reactive expense categories stream.
final allCategoriesProvider = StreamProvider<List<ExpenseCategory>>((ref) {
  return ref.watch(appDatabaseProvider).watchAllCategories();
});

/// Reactive currency rates stream.
final currencyRatesProvider = StreamProvider<List<CurrencyRate>>((ref) {
  return ref.watch(appDatabaseProvider).watchCurrencyRates();
});

/// Reactive single-trip detail stream.
final tripByIdProvider =
    StreamProvider.family<TripWithSpent?, String>((ref, tripId) {
  return ref.watch(appDatabaseProvider).watchTripById(tripId);
});

/// Reactive trip expenses stream.
final tripExpensesProvider =
    StreamProvider.family<List<ExpenseWithMeta>, String>((ref, tripId) {
  return ref.watch(appDatabaseProvider).watchExpensesForTrip(tripId);
});

/// Reactive private vehicles stream.
final vehiclesProvider = StreamProvider<List<Vehicle>>((ref) {
  return ref.watch(appDatabaseProvider).watchVehicles();
});

/// Reactive annual toll passes stream.
final annualTollPassesProvider =
    StreamProvider<List<AnnualPassWithAllocations>>((ref) {
  return ref.watch(appDatabaseProvider).watchAnnualTollPasses();
});

/// Reactive trip transport summary stream.
final tripTransportSummaryProvider =
    StreamProvider.family<TripTransportSummary, String>((ref, tripId) {
  return ref.watch(appDatabaseProvider).watchTripTransportSummary(tripId);
});

/// Reactive trip budget summary stream.
final tripBudgetSummaryProvider =
    StreamProvider.family<TripBudgetSummary, String>((ref, tripId) {
  return ref.watch(appDatabaseProvider).watchTripBudgetSummary(tripId);
});

/// Reactive trip members stream.
final tripMembersProvider =
    StreamProvider.family<List<TripMember>, String>((ref, tripId) {
  return ref.watch(appDatabaseProvider).watchTripMembers(tripId);
});

/// Reactive trip group split & settlement summary stream.
final tripGroupSummaryProvider =
    StreamProvider.family<TripGroupSummary, String>((ref, tripId) {
  return ref.watch(appDatabaseProvider).watchTripGroupSummary(tripId);
});

/// Reactive trip itinerary activities stream.
final tripItinerariesProvider =
    StreamProvider.family<List<DailyItinerary>, String>((ref, tripId) {
  return ref.watch(appDatabaseProvider).watchTripItineraries(tripId);
});

/// Reactive attachments stream for an expense/fuel/toll/transport item.
final ownerAttachmentsProvider =
    StreamProvider.family<List<Attachment>, ({String ownerType, String ownerId})>(
        (ref, key) {
  return ref
      .watch(appDatabaseProvider)
      .watchAttachmentsForOwner(key.ownerType, key.ownerId);
});

/// Reactive attachment counts keyed by expenseId for a trip.
final tripAttachmentCountsProvider =
    StreamProvider.family<Map<String, int>, String>((ref, tripId) {
  return ref.watch(appDatabaseProvider).watchAttachmentCountsForTrip(tripId);
});

/// Reactive full analytics summary stream (optional tripId filter).
final fullAnalyticsProvider =
    StreamProvider.family<FullAnalyticsSummary, String?>((ref, tripId) {
  return ref.watch(appDatabaseProvider).watchFullAnalytics(tripId: tripId);
});

/// Reactive in-app notifications stream.
final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  return ref.watch(appDatabaseProvider).watchNotifications();
});

/// Reactive unread notification count stream.
final unreadNotificationCountProvider = StreamProvider<int>((ref) {
  return ref.watch(appDatabaseProvider).watchUnreadNotificationCount();
});
