import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../constants/app_constants.dart';
import '../utils/budget_calculator.dart';
import '../utils/group_split_calculator.dart';
import 'tables.dart';

part 'app_database.g.dart';

const _uuid = Uuid();

/// Thrown when an identical expense is detected within 60 seconds unless confirmed.
class DuplicateExpenseException implements Exception {
  const DuplicateExpenseException(this.existingExpense);

  final Expense existingExpense;

  @override
  String toString() =>
      'Similar expense "${existingExpense.title}" (${existingExpense.originalAmount}) already exists.';
}

class TripWithSpent {
  const TripWithSpent({
    required this.trip,
    required this.actualSpent,
  });

  final Trip trip;
  final double actualSpent;

  double get remainingBudget => trip.plannedBudget - actualSpent;

  List<String> get additionalDestinations {
    try {
      final decoded = jsonDecode(trip.additionalDestinationsJson);
      if (decoded is List) {
        return decoded.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList();
      }
    } catch (_) {}
    return const [];
  }

  List<String> get fullRouteStops => [
        trip.startingLocation,
        ...additionalDestinations,
        trip.destination,
      ];

  String get routeSummary => fullRouteStops.join(' → ');

  int get durationDays {
    final days = trip.returnDate.difference(trip.departureDate).inDays + 1;
    return days < 1 ? 1 : days;
  }

  double get perPersonAverage =>
      trip.travellerCount > 0 ? actualSpent / trip.travellerCount : actualSpent;
}

class ExpenseWithMeta {
  const ExpenseWithMeta({
    required this.expense,
    required this.category,
    required this.tripName,
    this.tripCurrency = AppConstants.defaultCurrencyCode,
  });

  final Expense expense;
  final ExpenseCategory category;
  final String tripName;
  final String tripCurrency;
}

class MonthlySpendingPoint {
  const MonthlySpendingPoint({
    required this.month,
    required this.amount,
  });

  final DateTime month;
  final double amount;
}

class CategorySpendingSlice {
  const CategorySpendingSlice({
    required this.parentGroup,
    required this.amount,
    required this.colorHex,
    required this.percentage,
  });

  final String parentGroup;
  final double amount;
  final int colorHex;
  final double percentage;
}

class AnnualPassWithAllocations {
  const AnnualPassWithAllocations({
    required this.pass,
    required this.allocations,
    required this.tripNamesById,
  });

  final AnnualTollPassesData pass;
  final List<AnnualPassAllocation> allocations;
  final Map<String, String> tripNamesById;

  double get totalAllocated =>
      allocations.fold<double>(0.0, (sum, a) => sum + a.allocatedAmount);

  double get remainingBalance => pass.purchaseCost - totalAllocated;
}

class AnnualPassAllocationDetail {
  const AnnualPassAllocationDetail({
    required this.allocation,
    required this.passName,
  });

  final AnnualPassAllocation allocation;
  final String passName;
}

enum TransportTimelineKind { publicLeg, privateLeg, fuel, toll, annualPass }

class TransportTimelineItem {
  const TransportTimelineItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.occurredAt,
    required this.paymentMethod,
    this.badge,
  });

  final String id;
  final TransportTimelineKind kind;
  final String title;
  final String subtitle;
  final double amount;
  final DateTime occurredAt;
  final String paymentMethod;
  final String? badge;
}

class TripTransportSummary {
  const TripTransportSummary({
    required this.transportLegs,
    required this.fuelEntries,
    required this.tollEntries,
    required this.passAllocations,
    required this.manualTransportExpenses,
    required this.totalLegsCost,
    required this.totalFuelCost,
    required this.totalFuelLitres,
    required this.totalTollCost,
    required this.eligibleTollCount,
    required this.eligibleTollAmount,
    required this.nonEligibleTollCount,
    required this.nonEligibleTollAmount,
    required this.totalAnnualPassAllocated,
    required this.totalManualTransportCost,
    required this.totalTransportCost,
    required this.odometerDistanceKm,
    required this.timelineItems,
  });

  final List<TransportEntry> transportLegs;
  final List<FuelEntry> fuelEntries;
  final List<TollEntry> tollEntries;
  final List<AnnualPassAllocationDetail> passAllocations;
  final List<ExpenseWithMeta> manualTransportExpenses;
  final double totalLegsCost;
  final double totalFuelCost;
  final double totalFuelLitres;
  final double totalTollCost;
  final int eligibleTollCount;
  final double eligibleTollAmount;
  final int nonEligibleTollCount;
  final double nonEligibleTollAmount;
  final double totalAnnualPassAllocated;
  final double totalManualTransportCost;
  final double totalTransportCost;
  final double odometerDistanceKm;
  final List<TransportTimelineItem> timelineItems;
}

class TripBudgetSummary {
  const TripBudgetSummary({
    required this.overall,
    required this.dailyLimit,
    required this.todaySpent,
    required this.maxDailySpent,
    required this.perPersonBudget,
    required this.perPersonSpent,
    required this.travellerCount,
    required this.categoryBudgets,
    required this.currencyCode,
  });

  final BudgetProgressItem overall;
  final double? dailyLimit;
  final double todaySpent;
  final double maxDailySpent;
  final double perPersonBudget;
  final double perPersonSpent;
  final int travellerCount;
  final List<BudgetProgressItem> categoryBudgets;
  final String currencyCode;

  bool get isDailyLimitExceeded =>
      dailyLimit != null && dailyLimit! > 0 && todaySpent > dailyLimit!;

  List<BudgetProgressItem> get activeAlerts => [
        if (overall.alertLevel != BudgetAlertLevel.normal) overall,
        ...categoryBudgets
            .where((c) => c.alertLevel != BudgetAlertLevel.normal),
      ];
}

class SettlementDetail {
  const SettlementDetail({
    required this.settlement,
    required this.fromName,
    required this.toName,
  });

  final Settlement settlement;
  final String fromName;
  final String toName;
}

class TripGroupSummary {
  const TripGroupSummary({
    required this.members,
    required this.memberLedgers,
    required this.suggestedTransfers,
    required this.settlementHistory,
    required this.totalTripExpense,
    required this.currencyCode,
  });

  final List<TripMember> members;
  final List<MemberLedgerSummary> memberLedgers;
  final List<SuggestedSettlementTransfer> suggestedTransfers;
  final List<SettlementDetail> settlementHistory;
  final double totalTripExpense;
  final String currencyCode;
}

class DailySpendingPoint {
  const DailySpendingPoint({
    required this.day,
    required this.amount,
  });

  final DateTime day;
  final double amount;
}

class SpendingTrendPoint {
  const SpendingTrendPoint({
    required this.date,
    required this.dailyAmount,
    required this.cumulativeAmount,
  });

  final DateTime date;
  final double dailyAmount;
  final double cumulativeAmount;
}

class TransportBreakdownSlice {
  const TransportBreakdownSlice({
    required this.label,
    required this.amount,
    required this.colorHex,
    required this.percentage,
  });

  final String label;
  final double amount;
  final int colorHex;
  final double percentage;
}

class TripComparisonPoint {
  const TripComparisonPoint({
    required this.tripId,
    required this.tripName,
    required this.plannedBudget,
    required this.actualSpent,
    required this.perPersonCost,
  });

  final String tripId;
  final String tripName;
  final double plannedBudget;
  final double actualSpent;
  final double perPersonCost;
}

class BudgetVsActualPoint {
  const BudgetVsActualPoint({
    required this.categoryGroup,
    required this.planned,
    required this.actual,
  });

  final String categoryGroup;
  final double planned;
  final double actual;
}

class FuelAnalyticsSummary {
  const FuelAnalyticsSummary({
    required this.totalLitres,
    required this.totalCost,
    required this.avgPricePerLitre,
    required this.refillCount,
    required this.entries,
  });

  final double totalLitres;
  final double totalCost;
  final double avgPricePerLitre;
  final int refillCount;
  final List<FuelEntry> entries;
}

class AccommodationAnalyticsSummary {
  const AccommodationAnalyticsSummary({
    required this.totalCost,
    required this.sharePercentage,
    required this.bySubCategory,
  });

  final double totalCost;
  final double sharePercentage;
  final Map<String, double> bySubCategory;
}

class FullAnalyticsSummary {
  const FullAnalyticsSummary({
    required this.currencyCode,
    required this.totalSpending,
    required this.averagePerTrip,
    required this.categorySlices,
    required this.dailySpending,
    required this.spendingTrend,
    required this.transportBreakdown,
    required this.monthlySpending,
    required this.tripComparisons,
    required this.budgetVsActual,
    required this.fuelAnalysis,
    required this.accommodationAnalysis,
    required this.matchingExpenses,
  });

  final String currencyCode;
  final double totalSpending;
  final double averagePerTrip;
  final List<CategorySpendingSlice> categorySlices;
  final List<DailySpendingPoint> dailySpending;
  final List<SpendingTrendPoint> spendingTrend;
  final List<TransportBreakdownSlice> transportBreakdown;
  final List<MonthlySpendingPoint> monthlySpending;
  final List<TripComparisonPoint> tripComparisons;
  final List<BudgetVsActualPoint> budgetVsActual;
  final FuelAnalyticsSummary fuelAnalysis;
  final AccommodationAnalyticsSummary accommodationAnalysis;
  final List<ExpenseWithMeta> matchingExpenses;
}

class TripReportData {
  const TripReportData({
    required this.tripItem,
    required this.expenses,
    required this.transportSummary,
    required this.budgetSummary,
    required this.groupSummary,
    required this.itineraries,
    required this.attachmentCount,
  });

  final TripWithSpent tripItem;
  final List<ExpenseWithMeta> expenses;
  final TripTransportSummary transportSummary;
  final TripBudgetSummary budgetSummary;
  final TripGroupSummary groupSummary;
  final List<DailyItinerary> itineraries;
  final int attachmentCount;
}

class DashboardSummary {
  const DashboardSummary({
    required this.totalTrips,
    required this.activeTrips,
    required this.completedTrips,
    required this.totalTravelExpenses,
    required this.monthlyTravelExpenses,
    required this.averageCostPerTrip,
    required this.upcomingTrips,
    required this.recentTransactions,
    required this.monthlySpending,
    required this.categoryBreakdown,
    required this.currencyCode,
  });

  final int totalTrips;
  final int activeTrips;
  final int completedTrips;
  final double totalTravelExpenses;
  final double monthlyTravelExpenses;
  final double averageCostPerTrip;
  final List<TripWithSpent> upcomingTrips;
  final List<ExpenseWithMeta> recentTransactions;
  final List<MonthlySpendingPoint> monthlySpending;
  final List<CategorySpendingSlice> categoryBreakdown;
  final String currencyCode;

  static const DashboardSummary empty = DashboardSummary(
    totalTrips: 0,
    activeTrips: 0,
    completedTrips: 0,
    totalTravelExpenses: 0,
    monthlyTravelExpenses: 0,
    averageCostPerTrip: 0,
    upcomingTrips: [],
    recentTransactions: [],
    monthlySpending: [],
    categoryBreakdown: [],
    currencyCode: AppConstants.defaultCurrencyCode,
  );
}

@DriftDatabase(
  tables: [
    Users,
    Trips,
    TripMembers,
    Vehicles,
    ExpenseCategories,
    Expenses,
    ExpenseSplits,
    TransportEntries,
    FuelEntries,
    AnnualTollPasses,
    AnnualPassAllocations,
    TollEntries,
    Budgets,
    DailyItineraries,
    Settlements,
    Attachments,
    CurrencyRates,
    AppNotifications,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await _seedReferenceData();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        // Explicit versioned migrations will be added here as schema evolves.
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
        await customStatement('PRAGMA journal_mode = WAL');
        await customStatement('PRAGMA synchronous = NORMAL');
        await customStatement('PRAGMA temp_store = MEMORY');
        await customStatement('PRAGMA cache_size = -8000');

        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_expenses_trip_deleted ON expenses(trip_id, deleted_at)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_expenses_occurred ON expenses(occurred_at)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_fuel_trip ON fuel_entries(trip_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_toll_trip ON toll_entries(trip_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_transport_trip ON transport_entries(trip_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_budgets_trip ON budgets(trip_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_splits_expense ON expense_splits(expense_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_attachments_owner ON attachments(owner_type, owner_id)',
        );
      },
    );
  }

  Future<void> _seedReferenceData() async {
    final now = DateTime.now();

    // Seed primary offline user profile (no dummy trips or expenses).
    await into(users).insertOnConflictUpdate(
      UsersCompanion.insert(
        id: 'local_primary_user',
        name: 'Traveller',
        defaultCurrency: const Value(AppConstants.defaultCurrencyCode),
        preferredLanguage: const Value(AppConstants.defaultLanguageCode),
        themeMode: const Value('system'),
        createdAt: now,
        updatedAt: now,
      ),
    );

    // Seed default nested categories across all 6 parent groups.
    await batch((b) {
      b.insertAllOnConflictUpdate(
        expenseCategories,
        DefaultCategories.all
            .map(
              (cat) => ExpenseCategoriesCompanion.insert(
                id: cat.id,
                userId: const Value('local_primary_user'),
                parentGroup: cat.parentGroup,
                name: cat.name,
                iconKey: cat.iconKey,
                colorHex: cat.colorHex,
                isCustom: const Value(false),
                createdAt: now,
                updatedAt: now,
              ),
            )
            .toList(),
      );

      b.insertAllOnConflictUpdate(
        currencyRates,
        AppConstants.supportedCurrencies
            .map(
              (spec) => CurrencyRatesCompanion.insert(
                currencyCode: spec.code,
                rateToInr: spec.defaultRateToInr,
                isManual: const Value(false),
                updatedAt: now,
              ),
            )
            .toList(),
      );
    });
  }

  // ---------------------------------------------------------------------------
  // User Profile & Preferences
  // ---------------------------------------------------------------------------

  Stream<User?> watchPrimaryUser() {
    return (select(users)..where((t) => t.id.equals('local_primary_user')))
        .watchSingleOrNull();
  }

  Future<void> updateThemeMode(String mode) async {
    await (update(users)..where((t) => t.id.equals('local_primary_user'))).write(
      UsersCompanion(
        themeMode: Value(mode),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> updateDefaultCurrency(String currencyCode) async {
    await (update(users)..where((t) => t.id.equals('local_primary_user'))).write(
      UsersCompanion(
        defaultCurrency: Value(currencyCode),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> updatePreferredLanguage(String languageCode) async {
    await (update(users)..where((t) => t.id.equals('local_primary_user'))).write(
      UsersCompanion(
        preferredLanguage: Value(languageCode),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> updateAppLockEnabled(bool enabled) async {
    await (update(users)..where((t) => t.id.equals('local_primary_user'))).write(
      UsersCompanion(
        appLockEnabled: Value(enabled),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> updateBudgetAlertsEnabled(bool enabled) async {
    await (update(users)..where((t) => t.id.equals('local_primary_user'))).write(
      UsersCompanion(
        budgetAlertsEnabled: Value(enabled),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> updateUserProfile({
    required String name,
    String? email,
    String? photoPath,
    bool clearPhoto = false,
  }) async {
    await (update(users)..where((t) => t.id.equals('local_primary_user'))).write(
      UsersCompanion(
        name: Value(name.trim().isEmpty ? 'Traveller' : name.trim()),
        email: Value(email?.trim().isEmpty == true ? null : email?.trim()),
        photoPath: clearPhoto
            ? const Value(null)
            : (photoPath != null ? Value(photoPath) : const Value.absent()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Currency Rates & Conversion
  // ---------------------------------------------------------------------------

  Stream<List<CurrencyRate>> watchCurrencyRates() {
    return (select(currencyRates)
          ..orderBy([(c) => OrderingTerm.asc(c.currencyCode)]))
        .watch();
  }

  Future<void> upsertCurrencyRate(
    String currencyCode,
    double rateToInr, {
    bool isManual = true,
  }) async {
    if (rateToInr <= 0) return;
    await into(currencyRates).insertOnConflictUpdate(
      CurrencyRatesCompanion.insert(
        currencyCode: currencyCode,
        rateToInr: rateToInr,
        isManual: Value(isManual),
        updatedAt: DateTime.now(),
      ),
    );
  }

  /// Converts [amount] from [fromCurrency] to [toCurrency] using INR as pivot.
  static double convertCurrency({
    required double amount,
    required String fromCurrency,
    required String toCurrency,
    required Map<String, double> ratesToInr,
  }) {
    if (fromCurrency == toCurrency) return amount;
    final fromRate = ratesToInr[fromCurrency] ?? 1.0;
    final toRate = ratesToInr[toCurrency] ?? 1.0;
    if (toRate <= 0) return amount;
    return (amount * fromRate) / toRate;
  }

  // ---------------------------------------------------------------------------
  // Categories (Default + Custom)
  // ---------------------------------------------------------------------------

  Stream<List<ExpenseCategory>> watchAllCategories() {
    return (select(expenseCategories)
          ..where((c) => c.deletedAt.isNull())
          ..orderBy([(c) => OrderingTerm.asc(c.parentGroup), (c) => OrderingTerm.asc(c.name)]))
        .watch();
  }

  Future<String> createCustomCategory({
    required String parentGroup,
    required String name,
    required String iconKey,
    required int colorHex,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }
    final id = 'cat_custom_${_uuid.v4()}';
    final now = DateTime.now();

    await into(expenseCategories).insert(
      ExpenseCategoriesCompanion.insert(
        id: id,
        userId: const Value('local_primary_user'),
        parentGroup: parentGroup,
        name: trimmed,
        iconKey: iconKey,
        colorHex: colorHex,
        isCustom: const Value(true),
        createdAt: now,
        updatedAt: now,
      ),
    );
    return id;
  }

  Future<void> updateCustomCategory({
    required String id,
    required String parentGroup,
    required String name,
    required String iconKey,
    required int colorHex,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }
    await (update(expenseCategories)
          ..where((c) => c.id.equals(id) & c.isCustom.equals(true)))
        .write(
      ExpenseCategoriesCompanion(
        parentGroup: Value(parentGroup),
        name: Value(trimmed),
        iconKey: Value(iconKey),
        colorHex: Value(colorHex),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteCustomCategory(String id) async {
    await (update(expenseCategories)
          ..where((c) => c.id.equals(id) & c.isCustom.equals(true)))
        .write(
      ExpenseCategoriesCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Trips
  // ---------------------------------------------------------------------------

  Stream<List<TripWithSpent>> watchAllTripsWithSpent() {
    final triggerQuery = customSelect(
      'SELECT 1',
      readsFrom: {trips, expenses},
    ).watch();

    return triggerQuery.asyncMap((_) async {
      final tripRows = await (select(trips)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.departureDate)]))
          .get();

      final expenseRows =
          await (select(expenses)..where((e) => e.deletedAt.isNull())).get();

      final spentByTrip = <String, double>{};
      for (final e in expenseRows) {
        spentByTrip[e.tripId] = (spentByTrip[e.tripId] ?? 0) + e.amount;
      }
      return tripRows
          .map(
            (trip) => TripWithSpent(
              trip: trip,
              actualSpent: spentByTrip[trip.id] ?? 0.0,
            ),
          )
          .toList();
    });
  }

  Stream<TripWithSpent?> watchTripById(String tripId) {
    final triggerQuery = customSelect(
      'SELECT 1',
      readsFrom: {trips, expenses},
    ).watch();

    return triggerQuery.asyncMap((_) async {
      final trip = await (select(trips)
            ..where((t) => t.id.equals(tripId) & t.deletedAt.isNull()))
          .getSingleOrNull();
      if (trip == null) return null;

      final tripExpenses = await (select(expenses)
            ..where((e) => e.tripId.equals(tripId) & e.deletedAt.isNull()))
          .get();

      final spent = tripExpenses.fold<double>(0.0, (sum, e) => sum + e.amount);
      return TripWithSpent(trip: trip, actualSpent: spent);
    });
  }

  Future<String> createTrip({
    required String name,
    required String startingLocation,
    required String destination,
    required DateTime departureDate,
    required DateTime returnDate,
    required int travellerCount,
    required String tripType,
    required double plannedBudget,
    List<String> additionalDestinations = const [],
    String? coverImagePath,
    String status = 'Upcoming',
    String description = '',
    String currencyCode = AppConstants.defaultCurrencyCode,
    bool isGroupTrip = false,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    final cleanedStops = additionalDestinations
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    await transaction(() async {
      await into(trips).insert(
        TripsCompanion.insert(
          id: id,
          userId: 'local_primary_user',
          name: name.trim(),
          startingLocation: startingLocation.trim(),
          destination: destination.trim(),
          additionalDestinationsJson: Value(jsonEncode(cleanedStops)),
          departureDate: departureDate,
          returnDate: returnDate,
          travellerCount: Value(travellerCount),
          tripType: tripType,
          description: Value(description.trim()),
          coverImagePath: Value(coverImagePath),
          plannedBudget: Value(plannedBudget),
          currencyCode: Value(currencyCode),
          status: Value(status),
          isGroupTrip: Value(isGroupTrip),
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Add self as default trip member so paidBy / split always has a valid owner.
      await into(tripMembers).insert(
        TripMembersCompanion.insert(
          id: _uuid.v4(),
          tripId: id,
          name: 'You',
          isSelf: const Value(true),
          createdAt: now,
          updatedAt: now,
        ),
      );

      if (plannedBudget > 0) {
        await into(budgets).insert(
          BudgetsCompanion.insert(
            id: _uuid.v4(),
            tripId: id,
            plannedAmount: plannedAmountOrZero(plannedBudget),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    });

    return id;
  }

  Future<void> updateTrip({
    required String tripId,
    required String name,
    required String startingLocation,
    required String destination,
    required DateTime departureDate,
    required DateTime returnDate,
    required int travellerCount,
    required String tripType,
    required double plannedBudget,
    List<String> additionalDestinations = const [],
    String? coverImagePath,
    bool clearCoverImage = false,
    required String status,
    String description = '',
    String currencyCode = AppConstants.defaultCurrencyCode,
    bool isGroupTrip = false,
  }) async {
    final now = DateTime.now();
    final cleanedStops = additionalDestinations
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    await transaction(() async {
      await (update(trips)..where((t) => t.id.equals(tripId))).write(
        TripsCompanion(
          name: Value(name.trim()),
          startingLocation: Value(startingLocation.trim()),
          destination: Value(destination.trim()),
          additionalDestinationsJson: Value(jsonEncode(cleanedStops)),
          departureDate: Value(departureDate),
          returnDate: Value(returnDate),
          travellerCount: Value(travellerCount),
          tripType: Value(tripType),
          description: Value(description.trim()),
          coverImagePath: clearCoverImage
              ? const Value(null)
              : (coverImagePath != null ? Value(coverImagePath) : const Value.absent()),
          plannedBudget: Value(plannedAmountOrZero(plannedBudget)),
          currencyCode: Value(currencyCode),
          status: Value(status),
          isGroupTrip: Value(isGroupTrip),
          updatedAt: Value(now),
        ),
      );

      final existingOverallBudget = await (select(budgets)
            ..where((b) => b.tripId.equals(tripId) & b.categoryGroup.isNull()))
          .getSingleOrNull();
      if (existingOverallBudget != null) {
        await (update(budgets)
              ..where((b) => b.id.equals(existingOverallBudget.id)))
            .write(
          BudgetsCompanion(
            plannedAmount: Value(plannedAmountOrZero(plannedBudget)),
            updatedAt: Value(now),
          ),
        );
      } else if (plannedBudget > 0) {
        await into(budgets).insert(
          BudgetsCompanion.insert(
            id: _uuid.v4(),
            tripId: tripId,
            plannedAmount: plannedAmountOrZero(plannedBudget),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    });
  }

  Future<void> updateTripStatus(String tripId, String status) async {
    await (update(trips)..where((t) => t.id.equals(tripId))).write(
      TripsCompanion(
        status: Value(status),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteTrip(String tripId) async {
    final now = DateTime.now();
    await transaction(() async {
      await (update(expenses)..where((e) => e.tripId.equals(tripId))).write(
        ExpensesCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      await (update(trips)..where((t) => t.id.equals(tripId))).write(
        TripsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
    });
  }

  double plannedAmountOrZero(double value) => value < 0 ? 0.0 : value;

  // ---------------------------------------------------------------------------
  // Expenses
  // ---------------------------------------------------------------------------

  Stream<List<ExpenseWithMeta>> watchExpensesForTrip(String tripId) {
    final triggerQuery = customSelect(
      'SELECT 1',
      readsFrom: {expenses, expenseCategories, trips},
    ).watch();

    return triggerQuery.asyncMap((_) async {
      final trip = await (select(trips)
            ..where((t) => t.id.equals(tripId) & t.deletedAt.isNull()))
          .getSingleOrNull();
      if (trip == null) return const [];

      final expenseRows = await (select(expenses)
            ..where((e) => e.tripId.equals(tripId) & e.deletedAt.isNull())
            ..orderBy([(e) => OrderingTerm.desc(e.occurredAt)]))
          .get();

      final categoryRows = await select(expenseCategories).get();
      final categoryMap = {for (final c in categoryRows) c.id: c};

      final results = <ExpenseWithMeta>[];
      for (final e in expenseRows) {
        final cat = categoryMap[e.categoryId];
        if (cat != null) {
          results.add(
            ExpenseWithMeta(
              expense: e,
              category: cat,
              tripName: trip.name,
              tripCurrency: trip.currencyCode,
            ),
          );
        }
      }
      return results;
    });
  }

  Future<String> addExpense({
    required String tripId,
    required String categoryId,
    required String title,
    required double amount,
    required DateTime dateTime,
    String paymentMethod = 'UPI',
    String location = '',
    String description = '',
    String notes = '',
    String originalCurrency = AppConstants.defaultCurrencyCode,
    double exchangeRate = 1.0,
    String? paidByMemberId,
    String splitType = 'Equally',
    List<ComputedMemberSplit>? explicitSplits,
    bool allowDuplicate = false,
  }) async {
    final trimmedTitle = title.trim();
    if (!allowDuplicate) {
      final windowStart = dateTime.subtract(const Duration(seconds: 60));
      final windowEnd = dateTime.add(const Duration(seconds: 60));
      final candidates = await (select(expenses)
            ..where((e) =>
                e.tripId.equals(tripId) &
                e.categoryId.equals(categoryId) &
                e.deletedAt.isNull() &
                e.occurredAt.isBetweenValues(windowStart, windowEnd)))
          .get();

      for (final existing in candidates) {
        if (existing.title.toLowerCase() == trimmedTitle.toLowerCase() &&
            (existing.originalAmount - amount).abs() < 0.01 &&
            existing.originalCurrency == originalCurrency) {
          throw DuplicateExpenseException(existing);
        }
      }
    }

    final id = _uuid.v4();
    final now = DateTime.now();
    final convertedAmount = amount * exchangeRate;

    await transaction(() async {
      String? resolvedPaidBy = paidByMemberId;
      if (resolvedPaidBy == null) {
        final selfMember = await (select(tripMembers)
              ..where((m) =>
                  m.tripId.equals(tripId) &
                  m.deletedAt.isNull() &
                  m.isSelf.equals(true)))
            .getSingleOrNull();
        resolvedPaidBy = selfMember?.id;
      }

      await into(expenses).insert(
        ExpensesCompanion.insert(
          id: id,
          userId: 'local_primary_user',
          tripId: tripId,
          categoryId: categoryId,
          title: trimmedTitle,
          amount: convertedAmount,
          originalAmount: amount,
          originalCurrency: Value(originalCurrency),
          exchangeRate: Value(exchangeRate),
          occurredAt: dateTime,
          location: Value(location.trim()),
          paidByMemberId: Value(resolvedPaidBy),
          paymentMethod: Value(paymentMethod),
          description: Value(description.trim()),
          notes: Value(notes.trim()),
          splitType: Value(splitType),
          createdAt: now,
          updatedAt: now,
        ),
      );

      if (explicitSplits != null && explicitSplits.isNotEmpty) {
        for (final s in explicitSplits) {
          await into(expenseSplits).insert(
            ExpenseSplitsCompanion.insert(
              id: _uuid.v4(),
              expenseId: id,
              memberId: s.memberId,
              shareAmount: s.shareAmount,
              sharePercentage: Value(s.sharePercentage),
            ),
          );
        }
      }
    });

    await _evaluateBudgetAlertsForTrip(tripId);
    return id;
  }

  Future<void> updateExpense({
    required String expenseId,
    required String tripId,
    required String categoryId,
    required String title,
    required double amount,
    required DateTime dateTime,
    String paymentMethod = 'UPI',
    String location = '',
    String description = '',
    String notes = '',
    String originalCurrency = AppConstants.defaultCurrencyCode,
    double exchangeRate = 1.0,
    String? paidByMemberId,
    String splitType = 'Equally',
    List<ComputedMemberSplit>? explicitSplits,
  }) async {
    final now = DateTime.now();
    final convertedAmount = amount * exchangeRate;

    await transaction(() async {
      await (update(expenses)..where((e) => e.id.equals(expenseId))).write(
        ExpensesCompanion(
          tripId: Value(tripId),
          categoryId: Value(categoryId),
          title: Value(title.trim()),
          amount: Value(convertedAmount),
          originalAmount: Value(amount),
          originalCurrency: Value(originalCurrency),
          exchangeRate: Value(exchangeRate),
          occurredAt: Value(dateTime),
          location: Value(location.trim()),
          paidByMemberId: paidByMemberId != null
              ? Value(paidByMemberId)
              : const Value.absent(),
          paymentMethod: Value(paymentMethod),
          description: Value(description.trim()),
          notes: Value(notes.trim()),
          splitType: Value(splitType),
          updatedAt: Value(now),
        ),
      );

      if (explicitSplits != null) {
        await (delete(expenseSplits)
              ..where((s) => s.expenseId.equals(expenseId)))
            .go();
        for (final s in explicitSplits) {
          await into(expenseSplits).insert(
            ExpenseSplitsCompanion.insert(
              id: _uuid.v4(),
              expenseId: expenseId,
              memberId: s.memberId,
              shareAmount: s.shareAmount,
              sharePercentage: Value(s.sharePercentage),
            ),
          );
        }
      }
    });
    await _evaluateBudgetAlertsForTrip(tripId);
  }

  Future<List<ExpenseSplit>> getExpenseSplits(String expenseId) {
    return (select(expenseSplits)..where((s) => s.expenseId.equals(expenseId)))
        .get();
  }

  Future<void> deleteExpense(String expenseId) async {
    final now = DateTime.now();
    await (update(expenses)..where((e) => e.id.equals(expenseId))).write(
      ExpensesCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Phase 3: Vehicles, Fuel, Tolls, Annual Passes & Mixed Transport
  // ---------------------------------------------------------------------------

  Stream<List<Vehicle>> watchVehicles() {
    return (select(vehicles)
          ..where((v) => v.deletedAt.isNull())
          ..orderBy([
            (v) => OrderingTerm.desc(v.isDefault),
            (v) => OrderingTerm.asc(v.name),
          ]))
        .watch();
  }

  Future<String> createVehicle({
    required String name,
    required String vehicleType,
    required String fuelType,
    required double mileage,
    String? registrationNumber,
    double tankCapacity = 0.0,
    double defaultStartOdometer = 0.0,
    bool isDefault = false,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();

    await transaction(() async {
      if (isDefault) {
        await update(vehicles).write(const VehiclesCompanion(isDefault: Value(false)));
      }
      await into(vehicles).insert(
        VehiclesCompanion.insert(
          id: id,
          userId: 'local_primary_user',
          name: name.trim(),
          vehicleType: vehicleType,
          registrationNumber: Value(registrationNumber?.trim()),
          fuelType: fuelType,
          mileage: mileage <= 0 ? 15.0 : mileage,
          tankCapacity: Value(tankCapacity < 0 ? 0.0 : tankCapacity),
          defaultStartOdometer:
              Value(defaultStartOdometer < 0 ? 0.0 : defaultStartOdometer),
          isDefault: Value(isDefault),
          createdAt: now,
          updatedAt: now,
        ),
      );
    });
    return id;
  }

  Future<void> updateVehicle({
    required String id,
    required String name,
    required String vehicleType,
    required String fuelType,
    required double mileage,
    String? registrationNumber,
    double tankCapacity = 0.0,
    double defaultStartOdometer = 0.0,
    bool isDefault = false,
  }) async {
    await transaction(() async {
      if (isDefault) {
        await update(vehicles).write(const VehiclesCompanion(isDefault: Value(false)));
      }
      await (update(vehicles)..where((v) => v.id.equals(id))).write(
        VehiclesCompanion(
          name: Value(name.trim()),
          vehicleType: Value(vehicleType),
          registrationNumber: Value(registrationNumber?.trim()),
          fuelType: Value(fuelType),
          mileage: Value(mileage <= 0 ? 15.0 : mileage),
          tankCapacity: Value(tankCapacity < 0 ? 0.0 : tankCapacity),
          defaultStartOdometer:
              Value(defaultStartOdometer < 0 ? 0.0 : defaultStartOdometer),
          isDefault: Value(isDefault),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  Future<void> deleteVehicle(String id) async {
    await (update(vehicles)..where((v) => v.id.equals(id))).write(
      VehiclesCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<String> addTransportLeg({
    required String tripId,
    required String mode, // 'public' or 'private'
    required String category,
    required String fromLocation,
    required String toLocation,
    required DateTime travelDate,
    String? vehicleId,
    int ticketCount = 1,
    int passengerCount = 1,
    double perPersonFare = 0.0,
    double bookingCharges = 0.0,
    required double totalFare,
    double? startOdometer,
    double? endOdometer,
    String paymentMethod = 'UPI',
    String? bookingId,
    String notes = '',
  }) async {
    final legId = _uuid.v4();
    final now = DateTime.now();

    await transaction(() async {
      final trip = await (select(trips)..where((t) => t.id.equals(tripId)))
          .getSingle();
      String? expenseId;

      if (totalFare > 0) {
        expenseId = _uuid.v4();
        final catId = DefaultCategories.resolveTransportExpenseCategoryId(category);
        final routeLabel = fromLocation.trim().isNotEmpty && toLocation.trim().isNotEmpty
            ? '${fromLocation.trim()} → ${toLocation.trim()}'
            : category;
        await into(expenses).insert(
          ExpensesCompanion.insert(
            id: expenseId,
            userId: 'local_primary_user',
            tripId: tripId,
            categoryId: catId,
            title: '$category: $routeLabel',
            amount: totalFare,
            originalAmount: totalFare,
            originalCurrency: Value(trip.currencyCode),
            exchangeRate: const Value(1.0),
            occurredAt: travelDate,
            location: Value(toLocation.trim()),
            paymentMethod: Value(paymentMethod),
            notes: Value(notes.trim()),
            sourceModule: const Value('transport'),
            sourceRecordId: Value(legId),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      await into(transportEntries).insert(
        TransportEntriesCompanion.insert(
          id: legId,
          tripId: tripId,
          expenseId: Value(expenseId),
          mode: mode,
          category: category,
          vehicleId: Value(vehicleId),
          fromLocation: fromLocation.trim(),
          toLocation: toLocation.trim(),
          travelDate: travelDate,
          ticketCount: Value(ticketCount < 1 ? 1 : ticketCount),
          passengerCount: Value(passengerCount < 1 ? 1 : passengerCount),
          perPersonFare: Value(perPersonFare < 0 ? 0.0 : perPersonFare),
          bookingCharges: Value(bookingCharges < 0 ? 0.0 : bookingCharges),
          totalFare: Value(totalFare < 0 ? 0.0 : totalFare),
          startOdometer: Value(startOdometer),
          endOdometer: Value(endOdometer),
          paymentMethod: Value(paymentMethod),
          bookingId: Value(bookingId?.trim()),
          notes: Value(notes.trim()),
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    return legId;
  }

  Future<void> deleteTransportLeg(String legId) async {
    final now = DateTime.now();
    await transaction(() async {
      final leg = await (select(transportEntries)
            ..where((t) => t.id.equals(legId)))
          .getSingleOrNull();
      if (leg == null) return;

      await (update(transportEntries)..where((t) => t.id.equals(legId))).write(
        TransportEntriesCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      if (leg.expenseId != null) {
        await (update(expenses)..where((e) => e.id.equals(leg.expenseId!)))
            .write(
          ExpensesCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
          ),
        );
      }
    });
  }

  Future<String> addFuelEntry({
    required String tripId,
    String? vehicleId,
    required DateTime occurredAt,
    required double quantityLitres,
    required double pricePerLitre,
    double? totalAmountOverride,
    String location = '',
    String fuelStation = '',
    double? odometerReading,
    String paymentMethod = 'UPI',
  }) async {
    final fuelId = _uuid.v4();
    final now = DateTime.now();
    final computedTotal =
        totalAmountOverride ?? (quantityLitres * pricePerLitre);
    final safeTotal = computedTotal < 0 ? 0.0 : computedTotal;

    await transaction(() async {
      final trip = await (select(trips)..where((t) => t.id.equals(tripId)))
          .getSingle();
      String? expenseId;

      if (safeTotal > 0) {
        expenseId = _uuid.v4();
        final stationLabel = fuelStation.trim().isNotEmpty
            ? 'Fuel (${fuelStation.trim()})'
            : 'Fuel Refill';
        await into(expenses).insert(
          ExpensesCompanion.insert(
            id: expenseId,
            userId: 'local_primary_user',
            tripId: tripId,
            categoryId: 'cat_transport_fuel',
            title:
                '$stationLabel • ${quantityLitres.toStringAsFixed(2)} L',
            amount: safeTotal,
            originalAmount: safeTotal,
            originalCurrency: Value(trip.currencyCode),
            exchangeRate: const Value(1.0),
            occurredAt: occurredAt,
            location: Value(location.trim()),
            paymentMethod: Value(paymentMethod),
            sourceModule: const Value('fuel'),
            sourceRecordId: Value(fuelId),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      await into(fuelEntries).insert(
        FuelEntriesCompanion.insert(
          id: fuelId,
          tripId: tripId,
          vehicleId: Value(vehicleId),
          expenseId: Value(expenseId),
          occurredAt: occurredAt,
          location: Value(location.trim()),
          fuelStation: Value(fuelStation.trim()),
          quantityLitres: quantityLitres,
          pricePerLitre: pricePerLitre,
          totalAmount: safeTotal,
          odometerReading: Value(odometerReading),
          paymentMethod: Value(paymentMethod),
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    return fuelId;
  }

  Future<void> deleteFuelEntry(String fuelId) async {
    final now = DateTime.now();
    await transaction(() async {
      final entry = await (select(fuelEntries)..where((f) => f.id.equals(fuelId)))
          .getSingleOrNull();
      if (entry == null) return;

      await (update(fuelEntries)..where((f) => f.id.equals(fuelId))).write(
        FuelEntriesCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      if (entry.expenseId != null) {
        await (update(expenses)..where((e) => e.id.equals(entry.expenseId!)))
            .write(
          ExpensesCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
          ),
        );
      }
    });
  }

  Future<String> addTollEntry({
    required String tripId,
    String? vehicleId,
    String? annualPassId,
    required String plazaName,
    required double amount,
    required DateTime occurredAt,
    String paymentMode = 'FASTag',
    String tollPassType = 'Regular',
    bool isEligibleForAnnualPass = false,
  }) async {
    final tollId = _uuid.v4();
    final now = DateTime.now();
    final safeAmount = amount < 0 ? 0.0 : amount;

    await transaction(() async {
      final trip = await (select(trips)..where((t) => t.id.equals(tripId)))
          .getSingle();
      String? expenseId;

      if (safeAmount > 0) {
        expenseId = _uuid.v4();
        await into(expenses).insert(
          ExpensesCompanion.insert(
            id: expenseId,
            userId: 'local_primary_user',
            tripId: tripId,
            categoryId: 'cat_transport_toll',
            title: 'Toll: ${plazaName.trim()}',
            amount: safeAmount,
            originalAmount: safeAmount,
            originalCurrency: Value(trip.currencyCode),
            exchangeRate: const Value(1.0),
            occurredAt: occurredAt,
            location: Value(plazaName.trim()),
            paymentMethod: Value(paymentMode),
            sourceModule: const Value('toll'),
            sourceRecordId: Value(tollId),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      await into(tollEntries).insert(
        TollEntriesCompanion.insert(
          id: tollId,
          tripId: tripId,
          vehicleId: Value(vehicleId),
          expenseId: Value(expenseId),
          annualPassId: Value(annualPassId),
          plazaName: plazaName.trim(),
          amount: safeAmount,
          occurredAt: occurredAt,
          paymentMode: Value(paymentMode),
          tollPassType: Value(tollPassType),
          isEligibleForAnnualPass: Value(isEligibleForAnnualPass),
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    return tollId;
  }

  Future<void> deleteTollEntry(String tollId) async {
    final now = DateTime.now();
    await transaction(() async {
      final entry = await (select(tollEntries)..where((t) => t.id.equals(tollId)))
          .getSingleOrNull();
      if (entry == null) return;

      await (update(tollEntries)..where((t) => t.id.equals(tollId))).write(
        TollEntriesCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      if (entry.expenseId != null) {
        await (update(expenses)..where((e) => e.id.equals(entry.expenseId!)))
            .write(
          ExpensesCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
          ),
        );
      }
    });
  }

  Stream<List<AnnualPassWithAllocations>> watchAnnualTollPasses() {
    final trigger = customSelect(
      'SELECT 1',
      readsFrom: {annualTollPasses, annualPassAllocations, trips},
    ).watch();

    return trigger.asyncMap((_) async {
      final passes = await (select(annualTollPasses)
            ..orderBy([(p) => OrderingTerm.desc(p.createdAt)]))
          .get();
      final allocs = await select(annualPassAllocations).get();
      final allTrips = await (select(trips)
            ..where((t) => t.deletedAt.isNull()))
          .get();
      final tripNames = {for (final t in allTrips) t.id: t.name};

      return passes.map((pass) {
        final passAllocs = allocs.where((a) => a.passId == pass.id).toList();
        return AnnualPassWithAllocations(
          pass: pass,
          allocations: passAllocs,
          tripNamesById: tripNames,
        );
      }).toList();
    });
  }

  Future<String> createAnnualTollPass({
    required String passName,
    required double purchaseCost,
    required DateTime validFrom,
    required DateTime validTo,
    String notes = '',
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await into(annualTollPasses).insert(
      AnnualTollPassesCompanion.insert(
        id: id,
        userId: 'local_primary_user',
        passName: passName.trim(),
        purchaseCost: purchaseCost < 0 ? 0.0 : purchaseCost,
        validFrom: validFrom,
        validTo: validTo,
        notes: Value(notes.trim()),
        createdAt: now,
        updatedAt: now,
      ),
    );
    return id;
  }

  Future<String> allocateAnnualPassToTrip({
    required String passId,
    required String tripId,
    required double allocatedAmount,
  }) async {
    final allocId = _uuid.v4();
    final now = DateTime.now();
    final safeAmount = allocatedAmount < 0 ? 0.0 : allocatedAmount;

    await transaction(() async {
      final pass = await (select(annualTollPasses)
            ..where((p) => p.id.equals(passId)))
          .getSingle();
      final trip = await (select(trips)..where((t) => t.id.equals(tripId)))
          .getSingle();

      String? expenseId;
      if (safeAmount > 0) {
        expenseId = _uuid.v4();
        await into(expenses).insert(
          ExpensesCompanion.insert(
            id: expenseId,
            userId: 'local_primary_user',
            tripId: tripId,
            categoryId: 'cat_transport_toll',
            title: 'Annual Pass Share: ${pass.passName}',
            amount: safeAmount,
            originalAmount: safeAmount,
            originalCurrency: Value(trip.currencyCode),
            exchangeRate: const Value(1.0),
            occurredAt: now,
            paymentMethod: const Value('FASTag'),
            sourceModule: const Value('annual_pass'),
            sourceRecordId: Value(allocId),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      await into(annualPassAllocations).insert(
        AnnualPassAllocationsCompanion.insert(
          id: allocId,
          passId: passId,
          tripId: tripId,
          expenseId: Value(expenseId),
          allocatedAmount: safeAmount,
          createdAt: now,
        ),
      );
    });

    return allocId;
  }

  Future<void> removeAnnualPassAllocation(String allocationId) async {
    final now = DateTime.now();
    await transaction(() async {
      final alloc = await (select(annualPassAllocations)
            ..where((a) => a.id.equals(allocationId)))
          .getSingleOrNull();
      if (alloc == null) return;

      await (delete(annualPassAllocations)
            ..where((a) => a.id.equals(allocationId)))
          .go();
      if (alloc.expenseId != null) {
        await (update(expenses)..where((e) => e.id.equals(alloc.expenseId!)))
            .write(
          ExpensesCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
          ),
        );
      }
    });
  }

  Stream<TripTransportSummary> watchTripTransportSummary(String tripId) {
    final trigger = customSelect(
      'SELECT 1',
      readsFrom: {
        transportEntries,
        fuelEntries,
        tollEntries,
        annualPassAllocations,
        annualTollPasses,
        expenses,
        expenseCategories,
      },
    ).watch();

    return trigger.asyncMap((_) async {
      final trip = await (select(trips)..where((t) => t.id.equals(tripId)))
          .getSingleOrNull();
      final tripName = trip?.name ?? '';
      final tripCurrency = trip?.currencyCode ?? AppConstants.defaultCurrencyCode;

      final legs = await (select(transportEntries)
            ..where((t) => t.tripId.equals(tripId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.travelDate)]))
          .get();

      final fuels = await (select(fuelEntries)
            ..where((f) => f.tripId.equals(tripId) & f.deletedAt.isNull())
            ..orderBy([(f) => OrderingTerm.desc(f.occurredAt)]))
          .get();

      final tolls = await (select(tollEntries)
            ..where((t) => t.tripId.equals(tripId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
          .get();

      final allocs = await (select(annualPassAllocations)
            ..where((a) => a.tripId.equals(tripId)))
          .get();
      final allPasses = await select(annualTollPasses).get();
      final passMap = {for (final p in allPasses) p.id: p};

      final allocDetails = allocs
          .map(
            (a) => AnnualPassAllocationDetail(
              allocation: a,
              passName: passMap[a.passId]?.passName ?? 'Annual Pass',
            ),
          )
          .toList();

      final allCats = await select(expenseCategories).get();
      final catMap = {for (final c in allCats) c.id: c};
      final manualExpenseRows = await (select(expenses)
            ..where((e) =>
                e.tripId.equals(tripId) &
                e.deletedAt.isNull() &
                e.sourceModule.equals('manual')))
          .get();

      final manualTransport = <ExpenseWithMeta>[];
      for (final e in manualExpenseRows) {
        final cat = catMap[e.categoryId];
        if (cat != null && cat.parentGroup == 'Transport') {
          manualTransport.add(
            ExpenseWithMeta(
              expense: e,
              category: cat,
              tripName: tripName,
              tripCurrency: tripCurrency,
            ),
          );
        }
      }

      double totalLegs = 0.0;
      double odoDistance = 0.0;
      for (final l in legs) {
        totalLegs += l.totalFare;
        if (l.startOdometer != null &&
            l.endOdometer != null &&
            l.endOdometer! > l.startOdometer!) {
          odoDistance += (l.endOdometer! - l.startOdometer!);
        }
      }

      double totalFuelCost = 0.0;
      double totalFuelLitres = 0.0;
      for (final f in fuels) {
        totalFuelCost += f.totalAmount;
        totalFuelLitres += f.quantityLitres;
      }

      double totalTollCost = 0.0;
      int eligibleCount = 0;
      double eligibleAmount = 0.0;
      int nonEligibleCount = 0;
      double nonEligibleAmount = 0.0;
      for (final t in tolls) {
        totalTollCost += t.amount;
        if (t.tollPassType == 'Annual Pass') {
          if (t.isEligibleForAnnualPass) {
            eligibleCount++;
            eligibleAmount += t.amount;
          } else {
            nonEligibleCount++;
            nonEligibleAmount += t.amount;
          }
        }
      }

      final totalPassAllocated = allocs.fold<double>(
        0.0,
        (sum, a) => sum + a.allocatedAmount,
      );
      final totalManualTransport = manualTransport.fold<double>(
        0.0,
        (sum, e) => sum + e.expense.amount,
      );

      final timeline = <TransportTimelineItem>[
        for (final l in legs)
          TransportTimelineItem(
            id: l.id,
            kind: l.mode == 'private'
                ? TransportTimelineKind.privateLeg
                : TransportTimelineKind.publicLeg,
            title: '${l.category}: ${l.fromLocation} → ${l.toLocation}',
            subtitle: l.mode == 'private'
                ? (l.startOdometer != null && l.endOdometer != null
                    ? 'Odo ${l.startOdometer!.toStringAsFixed(0)} → ${l.endOdometer!.toStringAsFixed(0)} km'
                    : 'Private Vehicle Expense')
                : '${l.passengerCount} pax • ${l.ticketCount} ticket(s)${l.bookingId != null && l.bookingId!.isNotEmpty ? ' • #${l.bookingId}' : ''}',
            amount: l.totalFare,
            occurredAt: l.travelDate,
            paymentMethod: l.paymentMethod,
            badge: l.mode == 'private' ? 'Private' : 'Public',
          ),
        for (final f in fuels)
          TransportTimelineItem(
            id: f.id,
            kind: TransportTimelineKind.fuel,
            title: f.fuelStation.isNotEmpty
                ? 'Fuel: ${f.fuelStation}'
                : 'Fuel Refill',
            subtitle:
                '${f.quantityLitres.toStringAsFixed(2)} L @ ${f.pricePerLitre.toStringAsFixed(2)}/L${f.location.isNotEmpty ? ' • ${f.location}' : ''}',
            amount: f.totalAmount,
            occurredAt: f.occurredAt,
            paymentMethod: f.paymentMethod,
            badge: 'Fuel',
          ),
        for (final t in tolls)
          TransportTimelineItem(
            id: t.id,
            kind: TransportTimelineKind.toll,
            title: 'Toll: ${t.plazaName}',
            subtitle: t.tollPassType == 'Annual Pass'
                ? 'Annual Pass (${t.isEligibleForAnnualPass ? "Eligible" : "Non-Eligible"})'
                : 'Regular Toll',
            amount: t.amount,
            occurredAt: t.occurredAt,
            paymentMethod: t.paymentMode,
            badge: t.tollPassType == 'Annual Pass' ? 'Pass Toll' : 'Toll',
          ),
        for (final a in allocDetails)
          TransportTimelineItem(
            id: a.allocation.id,
            kind: TransportTimelineKind.annualPass,
            title: 'Pass Allocation: ${a.passName}',
            subtitle: 'Allocated Annual Pass share',
            amount: a.allocation.allocatedAmount,
            occurredAt: a.allocation.createdAt,
            paymentMethod: 'FASTag',
            badge: 'Annual Pass',
          ),
      ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

      return TripTransportSummary(
        transportLegs: legs,
        fuelEntries: fuels,
        tollEntries: tolls,
        passAllocations: allocDetails,
        manualTransportExpenses: manualTransport,
        totalLegsCost: totalLegs,
        totalFuelCost: totalFuelCost,
        totalFuelLitres: totalFuelLitres,
        totalTollCost: totalTollCost,
        eligibleTollCount: eligibleCount,
        eligibleTollAmount: eligibleAmount,
        nonEligibleTollCount: nonEligibleCount,
        nonEligibleTollAmount: nonEligibleAmount,
        totalAnnualPassAllocated: totalPassAllocated,
        totalManualTransportCost: totalManualTransport,
        totalTransportCost: totalLegs +
            totalFuelCost +
            totalTollCost +
            totalPassAllocated +
            totalManualTransport,
        odometerDistanceKm: odoDistance,
        timelineItems: timeline,
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Phase 4: Budget Management, Group Expense Splitting & Day-wise Itinerary
  // ---------------------------------------------------------------------------

  Stream<TripBudgetSummary> watchTripBudgetSummary(String tripId) {
    final trigger = customSelect(
      'SELECT 1',
      readsFrom: {trips, budgets, expenses, expenseCategories},
    ).watch();

    return trigger.asyncMap((_) async {
      final trip = await (select(trips)..where((t) => t.id.equals(tripId)))
          .getSingle();
      final budgetRows = await (select(budgets)
            ..where((b) => b.tripId.equals(tripId)))
          .get();
      final expenseRows = await (select(expenses)
            ..where((e) => e.tripId.equals(tripId) & e.deletedAt.isNull()))
          .get();
      final allCats = await select(expenseCategories).get();
      final catMap = {for (final c in allCats) c.id: c};

      final overallRow =
          budgetRows.where((b) => b.categoryGroup == null).firstOrNull;
      final overallPlanned =
          overallRow?.plannedAmount ?? trip.plannedBudget;
      final dailyLimit = overallRow?.dailyLimit;
      final alertAt80 = overallRow?.alertAt80 ?? true;
      final alertAt100 = overallRow?.alertAt100 ?? true;

      final categoryPlanned = <String, double>{};
      for (final b in budgetRows) {
        if (b.categoryGroup != null) {
          categoryPlanned[b.categoryGroup!] = b.plannedAmount;
        }
      }

      double totalSpent = 0.0;
      double todaySpent = 0.0;
      final now = DateTime.now();
      final dailyTotals = <String, double>{};
      final groupSpent = <String, double>{};

      for (final e in expenseRows) {
        totalSpent += e.amount;
        final dKey =
            '${e.occurredAt.year}-${e.occurredAt.month}-${e.occurredAt.day}';
        dailyTotals[dKey] = (dailyTotals[dKey] ?? 0.0) + e.amount;
        if (e.occurredAt.year == now.year &&
            e.occurredAt.month == now.month &&
            e.occurredAt.day == now.day) {
          todaySpent += e.amount;
        }
        final group = catMap[e.categoryId]?.parentGroup ?? 'Other';
        groupSpent[group] = (groupSpent[group] ?? 0.0) + e.amount;
      }

      final maxDaily = dailyTotals.values.fold<double>(
        0.0,
        (maxVal, v) => v > maxVal ? v : maxVal,
      );

      final categoryItems = DefaultCategories.parentGroups.map((group) {
        return BudgetProgressItem(
          label: group,
          planned: categoryPlanned[group] ?? 0.0,
          spent: groupSpent[group] ?? 0.0,
          alertAt80: alertAt80,
          alertAt100: alertAt100,
        );
      }).toList();

      final pax = trip.travellerCount < 1 ? 1 : trip.travellerCount;

      return TripBudgetSummary(
        overall: BudgetProgressItem(
          label: 'Overall Trip Budget',
          planned: overallPlanned,
          spent: totalSpent,
          alertAt80: alertAt80,
          alertAt100: alertAt100,
        ),
        dailyLimit: dailyLimit,
        todaySpent: todaySpent,
        maxDailySpent: maxDaily,
        perPersonBudget: overallPlanned / pax,
        perPersonSpent: totalSpent / pax,
        travellerCount: pax,
        categoryBudgets: categoryItems,
        currencyCode: trip.currencyCode,
      );
    });
  }

  Future<void> saveTripBudgetSettings({
    required String tripId,
    required double overallPlanned,
    double? dailyLimit,
    bool alertAt80 = true,
    bool alertAt100 = true,
    required Map<String, double> categoryBudgets,
  }) async {
    final now = DateTime.now();
    final safeOverall = plannedAmountOrZero(overallPlanned);
    final safeDaily = (dailyLimit != null && dailyLimit > 0) ? dailyLimit : null;

    await transaction(() async {
      await (update(trips)..where((t) => t.id.equals(tripId))).write(
        TripsCompanion(
          plannedBudget: Value(safeOverall),
          updatedAt: Value(now),
        ),
      );

      await (delete(budgets)..where((b) => b.tripId.equals(tripId))).go();

      await into(budgets).insert(
        BudgetsCompanion.insert(
          id: _uuid.v4(),
          tripId: tripId,
          plannedAmount: safeOverall,
          dailyLimit: Value(safeDaily),
          alertAt80: Value(alertAt80),
          alertAt100: Value(alertAt100),
          createdAt: now,
          updatedAt: now,
        ),
      );

      for (final entry in categoryBudgets.entries) {
        if (entry.value > 0) {
          await into(budgets).insert(
            BudgetsCompanion.insert(
              id: _uuid.v4(),
              tripId: tripId,
              categoryGroup: Value(entry.key),
              plannedAmount: entry.value,
              alertAt80: Value(alertAt80),
              alertAt100: Value(alertAt100),
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
      }
    });
  }

  // Group Travellers & Settlements

  Stream<List<TripMember>> watchTripMembers(String tripId) {
    return (select(tripMembers)
          ..where((m) => m.tripId.equals(tripId) & m.deletedAt.isNull())
          ..orderBy([
            (m) => OrderingTerm.desc(m.isSelf),
            (m) => OrderingTerm.asc(m.createdAt),
          ]))
        .watch();
  }

  Future<String> addTripMember({
    required String tripId,
    required String name,
    String? phoneOrEmail,
    double initialContribution = 0.0,
    String avatarColorHex = '#2B4EFF',
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();

    await transaction(() async {
      await into(tripMembers).insert(
        TripMembersCompanion.insert(
          id: id,
          tripId: tripId,
          name: name.trim(),
          phoneOrEmail: Value(phoneOrEmail?.trim()),
          initialContribution:
              Value(initialContribution < 0 ? 0.0 : initialContribution),
          avatarColorHex: Value(avatarColorHex),
          isSelf: const Value(false),
          createdAt: now,
          updatedAt: now,
        ),
      );

      final activeCount = await (select(tripMembers)
            ..where((m) => m.tripId.equals(tripId) & m.deletedAt.isNull()))
          .get();
      final trip = await (select(trips)..where((t) => t.id.equals(tripId)))
          .getSingle();
      if (activeCount.length > trip.travellerCount || !trip.isGroupTrip) {
        await (update(trips)..where((t) => t.id.equals(tripId))).write(
          TripsCompanion(
            travellerCount: Value(
              activeCount.length > trip.travellerCount
                  ? activeCount.length
                  : trip.travellerCount,
            ),
            isGroupTrip: Value(activeCount.length > 1),
            updatedAt: Value(now),
          ),
        );
      }
    });

    return id;
  }

  Future<void> updateTripMember({
    required String memberId,
    required String name,
    String? phoneOrEmail,
    double initialContribution = 0.0,
  }) async {
    await (update(tripMembers)..where((m) => m.id.equals(memberId))).write(
      TripMembersCompanion(
        name: Value(name.trim()),
        phoneOrEmail: Value(phoneOrEmail?.trim()),
        initialContribution:
            Value(initialContribution < 0 ? 0.0 : initialContribution),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteTripMember(String memberId) async {
    final now = DateTime.now();
    await (update(tripMembers)
          ..where((m) => m.id.equals(memberId) & m.isSelf.equals(false)))
        .write(
      TripMembersCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  Future<String> recordSettlement({
    required String tripId,
    required String fromMemberId,
    required String toMemberId,
    required double amount,
    String paymentMethod = 'UPI',
    String notes = '',
  }) async {
    final id = _uuid.v4();
    await into(settlements).insert(
      SettlementsCompanion.insert(
        id: id,
        tripId: tripId,
        fromMemberId: fromMemberId,
        toMemberId: toMemberId,
        amount: amount < 0 ? 0.0 : amount,
        paymentMethod: Value(paymentMethod),
        settledAt: DateTime.now(),
        notes: Value(notes.trim()),
      ),
    );
    return id;
  }

  Future<void> deleteSettlement(String settlementId) async {
    await (delete(settlements)..where((s) => s.id.equals(settlementId))).go();
  }

  Stream<TripGroupSummary> watchTripGroupSummary(String tripId) {
    final trigger = customSelect(
      'SELECT 1',
      readsFrom: {tripMembers, expenses, expenseSplits, settlements, trips},
    ).watch();

    return trigger.asyncMap((_) async {
      final trip = await (select(trips)..where((t) => t.id.equals(tripId)))
          .getSingle();
      final members = await (select(tripMembers)
            ..where((m) => m.tripId.equals(tripId) & m.deletedAt.isNull())
            ..orderBy([
              (m) => OrderingTerm.desc(m.isSelf),
              (m) => OrderingTerm.asc(m.createdAt),
            ]))
          .get();

      final memberMap = {for (final m in members) m.id: m};
      final selfMember = members.where((m) => m.isSelf).firstOrNull ??
          (members.isNotEmpty ? members.first : null);

      final tripExpenses = await (select(expenses)
            ..where((e) => e.tripId.equals(tripId) & e.deletedAt.isNull()))
          .get();

      final expenseIds = tripExpenses.map((e) => e.id).toList();
      final splitRows = expenseIds.isEmpty
          ? <ExpenseSplit>[]
          : await (select(expenseSplits)
                ..where((s) => s.expenseId.isIn(expenseIds)))
              .get();

      final splitsByExpense = <String, List<ExpenseSplit>>{};
      for (final s in splitRows) {
        splitsByExpense.putIfAbsent(s.expenseId, () => []).add(s);
      }

      final settlementRows = await (select(settlements)
            ..where((s) => s.tripId.equals(tripId))
            ..orderBy([(s) => OrderingTerm.desc(s.settledAt)]))
          .get();

      final paidByMember = <String, double>{};
      final shareByMember = <String, double>{};
      final settledPaidByMember = <String, double>{};
      final settledRecvByMember = <String, double>{};

      double totalTripExpense = 0.0;
      final memberIds = members.map((m) => m.id).toList();

      for (final e in tripExpenses) {
        totalTripExpense += e.amount;
        final payerId = (e.paidByMemberId != null &&
                memberMap.containsKey(e.paidByMemberId))
            ? e.paidByMemberId!
            : selfMember?.id;
        if (payerId != null) {
          paidByMember[payerId] = (paidByMember[payerId] ?? 0.0) + e.amount;
        }

        final explicit = splitsByExpense[e.id];
        if (explicit != null && explicit.isNotEmpty) {
          for (final s in explicit) {
            if (memberMap.containsKey(s.memberId)) {
              shareByMember[s.memberId] =
                  (shareByMember[s.memberId] ?? 0.0) + s.shareAmount;
            }
          }
        } else if (memberIds.isNotEmpty) {
          // Default equal split for expenses without explicit split rows
          final equalSplits = GroupSplitCalculator.computeSplits(
            totalAmount: e.amount,
            splitType: 'Equally',
            participantIds: memberIds,
          );
          for (final s in equalSplits) {
            shareByMember[s.memberId] =
                (shareByMember[s.memberId] ?? 0.0) + s.shareAmount;
          }
        }
      }

      for (final s in settlementRows) {
        settledPaidByMember[s.fromMemberId] =
            (settledPaidByMember[s.fromMemberId] ?? 0.0) + s.amount;
        settledRecvByMember[s.toMemberId] =
            (settledRecvByMember[s.toMemberId] ?? 0.0) + s.amount;
      }

      final ledgers = members.map((m) {
        return MemberLedgerSummary(
          memberId: m.id,
          name: m.name,
          initialContribution: m.initialContribution,
          paidExpenses: paidByMember[m.id] ?? 0.0,
          totalShare: shareByMember[m.id] ?? 0.0,
          settlementsPaid: settledPaidByMember[m.id] ?? 0.0,
          settlementsReceived: settledRecvByMember[m.id] ?? 0.0,
        );
      }).toList();

      final suggested = GroupSplitCalculator.solveSettlements(ledgers);

      final history = settlementRows.map((s) {
        return SettlementDetail(
          settlement: s,
          fromName: memberMap[s.fromMemberId]?.name ?? 'Member',
          toName: memberMap[s.toMemberId]?.name ?? 'Member',
        );
      }).toList();

      return TripGroupSummary(
        members: members,
        memberLedgers: ledgers,
        suggestedTransfers: suggested,
        settlementHistory: history,
        totalTripExpense: totalTripExpense,
        currencyCode: trip.currencyCode,
      );
    });
  }

  // Day-wise Itinerary

  Stream<List<DailyItinerary>> watchTripItineraries(String tripId) {
    return (select(dailyItineraries)
          ..where((i) => i.tripId.equals(tripId))
          ..orderBy([
            (i) => OrderingTerm.asc(i.dayNumber),
            (i) => OrderingTerm.asc(i.createdAt),
          ]))
        .watch();
  }

  Future<String> addItineraryItem({
    required String tripId,
    required int dayNumber,
    required DateTime activityDate,
    required String title,
    String timeLabel = '',
    String location = '',
    String description = '',
    double estimatedCost = 0.0,
    double actualCost = 0.0,
    String notes = '',
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await into(dailyItineraries).insert(
      DailyItinerariesCompanion.insert(
        id: id,
        tripId: tripId,
        dayNumber: dayNumber < 1 ? 1 : dayNumber,
        activityDate: activityDate,
        timeLabel: Value(timeLabel.trim()),
        title: title.trim(),
        location: Value(location.trim()),
        description: Value(description.trim()),
        estimatedCost: Value(estimatedCost < 0 ? 0.0 : estimatedCost),
        actualCost: Value(actualCost < 0 ? 0.0 : actualCost),
        notes: Value(notes.trim()),
        createdAt: now,
        updatedAt: now,
      ),
    );
    return id;
  }

  Future<void> updateItineraryItem({
    required String id,
    required int dayNumber,
    required DateTime activityDate,
    required String title,
    String timeLabel = '',
    String location = '',
    String description = '',
    double estimatedCost = 0.0,
    double actualCost = 0.0,
    String notes = '',
    bool isCompleted = false,
  }) async {
    await (update(dailyItineraries)..where((i) => i.id.equals(id))).write(
      DailyItinerariesCompanion(
        dayNumber: Value(dayNumber < 1 ? 1 : dayNumber),
        activityDate: Value(activityDate),
        timeLabel: Value(timeLabel.trim()),
        title: Value(title.trim()),
        location: Value(location.trim()),
        description: Value(description.trim()),
        estimatedCost: Value(estimatedCost < 0 ? 0.0 : estimatedCost),
        actualCost: Value(actualCost < 0 ? 0.0 : actualCost),
        notes: Value(notes.trim()),
        isCompleted: Value(isCompleted),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> toggleItineraryCompleted(String id, bool isCompleted) async {
    await (update(dailyItineraries)..where((i) => i.id.equals(id))).write(
      DailyItinerariesCompanion(
        isCompleted: Value(isCompleted),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteItineraryItem(String id) async {
    await (delete(dailyItineraries)..where((i) => i.id.equals(id))).go();
  }

  // ---------------------------------------------------------------------------
  // Phase 5: Attachments / Receipts, Full Analytics & Trip Report Bundle
  // ---------------------------------------------------------------------------

  Stream<List<Attachment>> watchAttachmentsForOwner(
    String ownerType,
    String ownerId,
  ) {
    return (select(attachments)
          ..where(
              (a) => a.ownerType.equals(ownerType) & a.ownerId.equals(ownerId))
          ..orderBy([(a) => OrderingTerm.desc(a.createdAt)]))
        .watch();
  }

  Stream<Map<String, int>> watchAttachmentCountsForTrip(String tripId) {
    final trigger = customSelect(
      'SELECT 1',
      readsFrom: {attachments, expenses},
    ).watch();

    return trigger.asyncMap((_) async {
      final tripExpIds = await (select(expenses)
            ..where((e) => e.tripId.equals(tripId) & e.deletedAt.isNull()))
          .map((e) => e.id)
          .get();
      if (tripExpIds.isEmpty) return const {};

      final rows = await (select(attachments)
            ..where((a) =>
                a.ownerType.equals('expense') & a.ownerId.isIn(tripExpIds)))
          .get();

      final counts = <String, int>{};
      for (final r in rows) {
        counts[r.ownerId] = (counts[r.ownerId] ?? 0) + 1;
      }
      return counts;
    });
  }

  Future<String> addAttachment({
    required String ownerType,
    required String ownerId,
    required String filePath,
    required String fileType, // 'image' or 'pdf'
    String? ocrExtractedJson,
  }) async {
    final id = _uuid.v4();
    await into(attachments).insert(
      AttachmentsCompanion.insert(
        id: id,
        ownerType: ownerType,
        ownerId: ownerId,
        filePath: filePath,
        fileType: fileType,
        ocrExtractedJson: Value(ocrExtractedJson),
        createdAt: DateTime.now(),
      ),
    );
    return id;
  }

  Future<void> updateAttachmentOcrJson(String attachmentId, String ocrJson) async {
    await (update(attachments)..where((a) => a.id.equals(attachmentId))).write(
      AttachmentsCompanion(ocrExtractedJson: Value(ocrJson)),
    );
  }

  Future<void> deleteAttachment(String attachmentId) async {
    final existing = await (select(attachments)
          ..where((a) => a.id.equals(attachmentId)))
        .getSingleOrNull();
    await (delete(attachments)..where((a) => a.id.equals(attachmentId))).go();
    if (existing != null) {
      final f = File(existing.filePath);
      if (f.existsSync()) {
        try {
          await f.delete();
        } catch (_) {}
      }
    }
  }

  Stream<FullAnalyticsSummary> watchFullAnalytics({String? tripId}) {
    final trigger = customSelect(
      'SELECT 1',
      readsFrom: {
        trips,
        expenses,
        expenseCategories,
        budgets,
        fuelEntries,
        tollEntries,
        transportEntries,
        annualPassAllocations,
        users,
        currencyRates,
      },
    ).watch();

    return trigger.asyncMap((_) async {
      final user = await (select(users)
            ..where((u) => u.id.equals('local_primary_user')))
          .getSingleOrNull();
      final userCurrency =
          user?.defaultCurrency ?? AppConstants.defaultCurrencyCode;

      final rateRows = await select(currencyRates).get();
      final ratesToInr = {
        for (final r in rateRows) r.currencyCode: r.rateToInr,
      };

      final allTrips = await (select(trips)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.departureDate)]))
          .get();
      final tripMap = {for (final t in allTrips) t.id: t};

      final selectedTrip = tripId != null ? tripMap[tripId] : null;
      final displayCurrency = selectedTrip?.currencyCode ?? userCurrency;

      final allCategories = await select(expenseCategories).get();
      final catMap = {for (final c in allCategories) c.id: c};

      final expenseRows = await (select(expenses)
            ..where((e) =>
                e.deletedAt.isNull() &
                (tripId != null ? e.tripId.equals(tripId) : const Constant(true)))
            ..orderBy([(e) => OrderingTerm.asc(e.occurredAt)]))
          .get();

      double convertForDisplay(double amount, String fromCurrency) {
        return convertCurrency(
          amount: amount,
          fromCurrency: fromCurrency,
          toCurrency: displayCurrency,
          ratesToInr: ratesToInr,
        );
      }

      final matchingExpenses = <ExpenseWithMeta>[];
      final groupTotals = <String, double>{};
      final dailyMap = <DateTime, double>{};
      final tripSpentMap = <String, double>{};
      final accomSubMap = <String, double>{};
      double totalSpending = 0.0;
      double totalAccomCost = 0.0;

      final now = DateTime.now();
      final monthBuckets = <DateTime, double>{};
      for (var i = 5; i >= 0; i--) {
        monthBuckets[DateTime(now.year, now.month - i, 1)] = 0.0;
      }

      for (final e in expenseRows) {
        final t = tripMap[e.tripId];
        final cat = catMap[e.categoryId];
        if (t == null || cat == null) continue;

        final amt = convertForDisplay(e.amount, t.currencyCode);
        totalSpending += amt;
        tripSpentMap[t.id] = (tripSpentMap[t.id] ?? 0.0) + amt;

        matchingExpenses.add(
          ExpenseWithMeta(
            expense: e,
            category: cat,
            tripName: t.name,
            tripCurrency: t.currencyCode,
          ),
        );

        groupTotals[cat.parentGroup] =
            (groupTotals[cat.parentGroup] ?? 0.0) + amt;

        if (cat.parentGroup == 'Accommodation') {
          totalAccomCost += amt;
          accomSubMap[cat.name] = (accomSubMap[cat.name] ?? 0.0) + amt;
        }

        final dayKey =
            DateTime(e.occurredAt.year, e.occurredAt.month, e.occurredAt.day);
        dailyMap[dayKey] = (dailyMap[dayKey] ?? 0.0) + amt;

        final monthKey = DateTime(e.occurredAt.year, e.occurredAt.month, 1);
        if (monthBuckets.containsKey(monthKey)) {
          monthBuckets[monthKey] = (monthBuckets[monthKey] ?? 0.0) + amt;
        }
      }

      const groupColorMap = {
        'Transport': 0xFF2B4EFF,
        'Accommodation': 0xFF7C3AED,
        'Food & Dining': 0xFF14B8A6,
        'Sightseeing': 0xFFF59E0B,
        'Shopping': 0xFFEC4899,
        'Other': 0xFF64748B,
      };

      final categorySlices = groupTotals.entries
          .where((e) => e.value > 0)
          .map(
            (e) => CategorySpendingSlice(
              parentGroup: e.key,
              amount: e.value,
              colorHex: groupColorMap[e.key] ?? 0xFF64748B,
              percentage: totalSpending > 0 ? (e.value / totalSpending) * 100 : 0,
            ),
          )
          .toList()
        ..sort((a, b) => b.amount.compareTo(a.amount));

      final sortedDays = dailyMap.keys.toList()..sort();
      final dailyPoints = sortedDays
          .map((d) => DailySpendingPoint(day: d, amount: dailyMap[d]!))
          .toList();

      double running = 0.0;
      final trendPoints = sortedDays.map((d) {
        final dayAmt = dailyMap[d]!;
        running += dayAmt;
        return SpendingTrendPoint(
          date: d,
          dailyAmount: dayAmt,
          cumulativeAmount: running,
        );
      }).toList();

      // Transport breakdown (Fuel, Tolls & Pass, Public Legs, Private Vehicle, Manual)
      final fuelRows = await (select(fuelEntries)
            ..where((f) =>
                f.deletedAt.isNull() &
                (tripId != null ? f.tripId.equals(tripId) : const Constant(true))))
          .get();
      final tollRows = await (select(tollEntries)
            ..where((t) =>
                t.deletedAt.isNull() &
                (tripId != null ? t.tripId.equals(tripId) : const Constant(true))))
          .get();
      final legRows = await (select(transportEntries)
            ..where((l) =>
                l.deletedAt.isNull() &
                (tripId != null ? l.tripId.equals(tripId) : const Constant(true))))
          .get();
      final passRows = await (select(annualPassAllocations)
            ..where((a) =>
                tripId != null ? a.tripId.equals(tripId) : const Constant(true)))
          .get();

      double fuelSum = 0.0;
      double totalFuelLitres = 0.0;
      for (final f in fuelRows) {
        final t = tripMap[f.tripId];
        if (t == null) continue;
        fuelSum += convertForDisplay(f.totalAmount, t.currencyCode);
        totalFuelLitres += f.quantityLitres;
      }

      double tollSum = 0.0;
      for (final toll in tollRows) {
        final t = tripMap[toll.tripId];
        if (t == null) continue;
        tollSum += convertForDisplay(toll.amount, t.currencyCode);
      }
      for (final p in passRows) {
        final t = tripMap[p.tripId];
        if (t == null) continue;
        tollSum += convertForDisplay(p.allocatedAmount, t.currencyCode);
      }

      double publicSum = 0.0;
      double privateSum = 0.0;
      for (final l in legRows) {
        final t = tripMap[l.tripId];
        if (t == null) continue;
        final val = convertForDisplay(l.totalFare, t.currencyCode);
        if (l.mode == 'private') {
          privateSum += val;
        } else {
          publicSum += val;
        }
      }

      double manualTransportSum = 0.0;
      for (final m in matchingExpenses) {
        if (m.category.parentGroup == 'Transport' &&
            m.expense.sourceModule == 'manual') {
          manualTransportSum +=
              convertForDisplay(m.expense.amount, m.tripCurrency);
        }
      }

      final transportTotal =
          fuelSum + tollSum + publicSum + privateSum + manualTransportSum;
      final rawTransportMap = <String, MapEntry<double, int>>{
        'Fuel': MapEntry(fuelSum, 0xFF2B4EFF),
        'Tolls & Pass': MapEntry(tollSum, 0xFF7C3AED),
        'Public & Local': MapEntry(publicSum, 0xFF14B8A6),
        'Private Vehicle': MapEntry(privateSum, 0xFFF59E0B),
        'Other Transport': MapEntry(manualTransportSum, 0xFF64748B),
      };
      final transportSlices = rawTransportMap.entries
          .where((e) => e.value.key > 0)
          .map(
            (e) => TransportBreakdownSlice(
              label: e.key,
              amount: e.value.key,
              colorHex: e.value.value,
              percentage:
                  transportTotal > 0 ? (e.value.key / transportTotal) * 100 : 0,
            ),
          )
          .toList()
        ..sort((a, b) => b.amount.compareTo(a.amount));

      final monthlyPoints = monthBuckets.entries
          .map((e) => MonthlySpendingPoint(month: e.key, amount: e.value))
          .toList();

      final targetTrips = selectedTrip != null
          ? [selectedTrip]
          : allTrips.where((t) => t.status != 'Cancelled').take(8).toList();
      final tripComparisons = targetTrips.map((t) {
        final actual = tripSpentMap[t.id] ?? 0.0;
        final planned = convertForDisplay(t.plannedBudget, t.currencyCode);
        final pax = t.travellerCount < 1 ? 1 : t.travellerCount;
        return TripComparisonPoint(
          tripId: t.id,
          tripName: t.name,
          plannedBudget: planned,
          actualSpent: actual,
          perPersonCost: actual / pax,
        );
      }).toList();

      final budgetRows = await (select(budgets)
            ..where((b) =>
                b.categoryGroup.isNotNull() &
                (tripId != null ? b.tripId.equals(tripId) : const Constant(true))))
          .get();
      final plannedByGroup = <String, double>{};
      for (final b in budgetRows) {
        final t = tripMap[b.tripId];
        if (t == null || b.categoryGroup == null) continue;
        plannedByGroup[b.categoryGroup!] = (plannedByGroup[b.categoryGroup!] ??
                0.0) +
            convertForDisplay(b.plannedAmount, t.currencyCode);
      }

      final budgetVsActual = DefaultCategories.parentGroups
          .map(
            (g) => BudgetVsActualPoint(
              categoryGroup: g,
              planned: plannedByGroup[g] ?? 0.0,
              actual: groupTotals[g] ?? 0.0,
            ),
          )
          .where((p) => p.planned > 0 || p.actual > 0)
          .toList();

      final nonCancelledCount = targetTrips.length;
      final avgPerTrip =
          nonCancelledCount > 0 ? totalSpending / nonCancelledCount : 0.0;

      return FullAnalyticsSummary(
        currencyCode: displayCurrency,
        totalSpending: totalSpending,
        averagePerTrip: avgPerTrip,
        categorySlices: categorySlices,
        dailySpending: dailyPoints,
        spendingTrend: trendPoints,
        transportBreakdown: transportSlices,
        monthlySpending: monthlyPoints,
        tripComparisons: tripComparisons,
        budgetVsActual: budgetVsActual,
        fuelAnalysis: FuelAnalyticsSummary(
          totalLitres: totalFuelLitres,
          totalCost: fuelSum,
          avgPricePerLitre:
              totalFuelLitres > 0 ? fuelSum / totalFuelLitres : 0.0,
          refillCount: fuelRows.length,
          entries: fuelRows,
        ),
        accommodationAnalysis: AccommodationAnalyticsSummary(
          totalCost: totalAccomCost,
          sharePercentage:
              totalSpending > 0 ? (totalAccomCost / totalSpending) * 100 : 0.0,
          bySubCategory: accomSubMap,
        ),
        matchingExpenses: matchingExpenses.reversed.toList(),
      );
    });
  }

  Future<TripReportData> getTripReportData(String tripId) async {
    final tripItem = await watchTripById(tripId).first;
    if (tripItem == null) {
      throw StateError('Trip $tripId not found');
    }
    final expList = await watchExpensesForTrip(tripId).first;
    final transportSummary = await watchTripTransportSummary(tripId).first;
    final budgetSummary = await watchTripBudgetSummary(tripId).first;
    final groupSummary = await watchTripGroupSummary(tripId).first;
    final itineraries = await watchTripItineraries(tripId).first;
    final attachCounts = await watchAttachmentCountsForTrip(tripId).first;
    final totalAttachments =
        attachCounts.values.fold<int>(0, (sum, c) => sum + c);

    return TripReportData(
      tripItem: tripItem,
      expenses: expList,
      transportSummary: transportSummary,
      budgetSummary: budgetSummary,
      groupSummary: groupSummary,
      itineraries: itineraries,
      attachmentCount: totalAttachments,
    );
  }

  // ---------------------------------------------------------------------------
  // Phase 6: Notifications, Full Offline Backup/Restore & Data Reset
  // ---------------------------------------------------------------------------

  Stream<List<AppNotification>> watchNotifications() {
    return (select(appNotifications)
          ..orderBy([(n) => OrderingTerm.desc(n.createdAt)]))
        .watch();
  }

  Stream<int> watchUnreadNotificationCount() {
    return (select(appNotifications)..where((n) => n.isRead.equals(false)))
        .watch()
        .map((list) => list.length);
  }

  Future<void> markAllNotificationsRead() async {
    await (update(appNotifications)..where((n) => n.isRead.equals(false)))
        .write(const AppNotificationsCompanion(isRead: Value(true)));
  }

  Future<void> clearAllNotifications() async {
    await delete(appNotifications).go();
  }

  Future<void> _evaluateBudgetAlertsForTrip(String tripId) async {
    final user = await (select(users)
          ..where((u) => u.id.equals('local_primary_user')))
        .getSingleOrNull();
    if (user != null && !user.budgetAlertsEnabled) return;

    final trip = await (select(trips)..where((t) => t.id.equals(tripId)))
        .getSingleOrNull();
    if (trip == null) return;

    final summary = await watchTripBudgetSummary(tripId).first;
    final alerts = summary.activeAlerts;
    if (alerts.isEmpty) return;

    final existingNotifs = await (select(appNotifications)
          ..where((n) => n.tripId.equals(tripId)))
        .get();
    final existingTitles = existingNotifs.map((n) => n.title).toSet();

    for (final alert in alerts) {
      final isOver = alert.alertLevel == BudgetAlertLevel.overrun100;
      final title = isOver
          ? 'Budget Exceeded: ${trip.name} (${alert.label})'
          : '80% Budget Warning: ${trip.name} (${alert.label})';
      if (existingTitles.contains(title)) continue;

      final pct = (alert.ratio * 100).toStringAsFixed(0);
      await into(appNotifications).insert(
        AppNotificationsCompanion.insert(
          id: _uuid.v4(),
          tripId: Value(tripId),
          title: title,
          body:
              '${alert.label} reached $pct% (${alert.spent.toStringAsFixed(0)} / ${alert.planned.toStringAsFixed(0)} ${summary.currencyCode}).',
          severity: Value(isOver ? 'danger' : 'warning'),
          createdAt: DateTime.now(),
        ),
      );
    }
  }

  Future<String> exportFullBackupJson() async {
    final payload = <String, dynamic>{
      'app': AppConstants.appName,
      'schemaVersion': schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'tables': {
        'users': (await select(users).get()).map((e) => e.toJson()).toList(),
        'currencyRates':
            (await select(currencyRates).get()).map((e) => e.toJson()).toList(),
        'expenseCategories': (await select(expenseCategories).get())
            .map((e) => e.toJson())
            .toList(),
        'vehicles':
            (await select(vehicles).get()).map((e) => e.toJson()).toList(),
        'annualTollPasses': (await select(annualTollPasses).get())
            .map((e) => e.toJson())
            .toList(),
        'trips': (await select(trips).get()).map((e) => e.toJson()).toList(),
        'tripMembers':
            (await select(tripMembers).get()).map((e) => e.toJson()).toList(),
        'expenses':
            (await select(expenses).get()).map((e) => e.toJson()).toList(),
        'expenseSplits':
            (await select(expenseSplits).get()).map((e) => e.toJson()).toList(),
        'transportEntries': (await select(transportEntries).get())
            .map((e) => e.toJson())
            .toList(),
        'fuelEntries':
            (await select(fuelEntries).get()).map((e) => e.toJson()).toList(),
        'tollEntries':
            (await select(tollEntries).get()).map((e) => e.toJson()).toList(),
        'annualPassAllocations': (await select(annualPassAllocations).get())
            .map((e) => e.toJson())
            .toList(),
        'budgets':
            (await select(budgets).get()).map((e) => e.toJson()).toList(),
        'dailyItineraries': (await select(dailyItineraries).get())
            .map((e) => e.toJson())
            .toList(),
        'settlements':
            (await select(settlements).get()).map((e) => e.toJson()).toList(),
        'attachments':
            (await select(attachments).get()).map((e) => e.toJson()).toList(),
        'appNotifications': (await select(appNotifications).get())
            .map((e) => e.toJson())
            .toList(),
      },
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<void> restoreFromBackupJson(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic> ||
        decoded['app'] != AppConstants.appName ||
        decoded['tables'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid TripLedger backup file.');
    }

    final tables = decoded['tables'] as Map<String, dynamic>;
    List<Map<String, dynamic>> rowsOf(String key) {
      final list = tables[key];
      if (list is! List) return const [];
      return list.whereType<Map<String, dynamic>>().toList();
    }

    await transaction(() async {
      // Clear in reverse FK dependency order
      await delete(appNotifications).go();
      await delete(attachments).go();
      await delete(settlements).go();
      await delete(dailyItineraries).go();
      await delete(budgets).go();
      await delete(annualPassAllocations).go();
      await delete(tollEntries).go();
      await delete(fuelEntries).go();
      await delete(transportEntries).go();
      await delete(expenseSplits).go();
      await delete(expenses).go();
      await delete(tripMembers).go();
      await delete(trips).go();
      await delete(annualTollPasses).go();
      await delete(vehicles).go();
      await delete(expenseCategories).go();
      await delete(currencyRates).go();
      await delete(users).go();

      // Insert in FK dependency order
      for (final m in rowsOf('users')) {
        await into(users).insertOnConflictUpdate(User.fromJson(m));
      }
      for (final m in rowsOf('currencyRates')) {
        await into(currencyRates)
            .insertOnConflictUpdate(CurrencyRate.fromJson(m));
      }
      for (final m in rowsOf('expenseCategories')) {
        await into(expenseCategories)
            .insertOnConflictUpdate(ExpenseCategory.fromJson(m));
      }
      for (final m in rowsOf('vehicles')) {
        await into(vehicles).insertOnConflictUpdate(Vehicle.fromJson(m));
      }
      for (final m in rowsOf('annualTollPasses')) {
        await into(annualTollPasses)
            .insertOnConflictUpdate(AnnualTollPassesData.fromJson(m));
      }
      for (final m in rowsOf('trips')) {
        await into(trips).insertOnConflictUpdate(Trip.fromJson(m));
      }
      for (final m in rowsOf('tripMembers')) {
        await into(tripMembers).insertOnConflictUpdate(TripMember.fromJson(m));
      }
      for (final m in rowsOf('expenses')) {
        await into(expenses).insertOnConflictUpdate(Expense.fromJson(m));
      }
      for (final m in rowsOf('expenseSplits')) {
        await into(expenseSplits)
            .insertOnConflictUpdate(ExpenseSplit.fromJson(m));
      }
      for (final m in rowsOf('transportEntries')) {
        await into(transportEntries)
            .insertOnConflictUpdate(TransportEntry.fromJson(m));
      }
      for (final m in rowsOf('fuelEntries')) {
        await into(fuelEntries).insertOnConflictUpdate(FuelEntry.fromJson(m));
      }
      for (final m in rowsOf('tollEntries')) {
        await into(tollEntries).insertOnConflictUpdate(TollEntry.fromJson(m));
      }
      for (final m in rowsOf('annualPassAllocations')) {
        await into(annualPassAllocations)
            .insertOnConflictUpdate(AnnualPassAllocation.fromJson(m));
      }
      for (final m in rowsOf('budgets')) {
        await into(budgets).insertOnConflictUpdate(Budget.fromJson(m));
      }
      for (final m in rowsOf('dailyItineraries')) {
        await into(dailyItineraries)
            .insertOnConflictUpdate(DailyItinerary.fromJson(m));
      }
      for (final m in rowsOf('settlements')) {
        await into(settlements).insertOnConflictUpdate(Settlement.fromJson(m));
      }
      for (final m in rowsOf('attachments')) {
        await into(attachments).insertOnConflictUpdate(Attachment.fromJson(m));
      }
      for (final m in rowsOf('appNotifications')) {
        await into(appNotifications)
            .insertOnConflictUpdate(AppNotification.fromJson(m));
      }
    });
  }

  Future<void> clearAllTripData() async {
    await transaction(() async {
      await delete(appNotifications).go();
      await delete(attachments).go();
      await delete(settlements).go();
      await delete(dailyItineraries).go();
      await delete(budgets).go();
      await delete(annualPassAllocations).go();
      await delete(tollEntries).go();
      await delete(fuelEntries).go();
      await delete(transportEntries).go();
      await delete(expenseSplits).go();
      await delete(expenses).go();
      await delete(tripMembers).go();
      await delete(trips).go();
      await delete(annualTollPasses).go();
      await delete(vehicles).go();
    });
  }

  // ---------------------------------------------------------------------------
  // Reactive Home Dashboard Stream
  // ---------------------------------------------------------------------------

  Stream<DashboardSummary> watchDashboardSummary() {
    // Watch trips, expenses, categories, currency rates, and user together.
    final triggerQuery = customSelect(
      'SELECT 1',
      readsFrom: {trips, expenses, expenseCategories, users, currencyRates},
    ).watch();

    return triggerQuery.asyncMap((_) async {
      final user = await (select(users)
            ..where((u) => u.id.equals('local_primary_user')))
          .getSingleOrNull();
      final currencyCode = user?.defaultCurrency ?? AppConstants.defaultCurrencyCode;

      final rateRows = await select(currencyRates).get();
      final ratesToInr = {
        for (final r in rateRows) r.currencyCode: r.rateToInr,
      };

      final allTrips = await (select(trips)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.departureDate)]))
          .get();

      final allExpenses = await (select(expenses)
            ..where((e) => e.deletedAt.isNull())
            ..orderBy([(e) => OrderingTerm.desc(e.occurredAt)]))
          .get();

      final allCategories = await select(expenseCategories).get();

      final categoryMap = {for (final c in allCategories) c.id: c};
      final tripMap = {for (final t in allTrips) t.id: t};

      final now = DateTime.now();
      final currentMonthStart = DateTime(now.year, now.month, 1);

      final spentByTrip = <String, double>{};
      double totalExpenses = 0;
      double monthlyExpenses = 0;

      // Initialize last 6 months buckets in chronological order.
      final monthBuckets = <DateTime, double>{};
      for (var i = 5; i >= 0; i--) {
        final m = DateTime(now.year, now.month - i, 1);
        monthBuckets[m] = 0.0;
      }

      final groupTotals = <String, double>{};

      for (final e in allExpenses) {
        final trip = tripMap[e.tripId];
        if (trip == null) continue;

        spentByTrip[e.tripId] = (spentByTrip[e.tripId] ?? 0) + e.amount;

        final amountInUserCurrency = convertCurrency(
          amount: e.amount,
          fromCurrency: trip.currencyCode,
          toCurrency: currencyCode,
          ratesToInr: ratesToInr,
        );

        totalExpenses += amountInUserCurrency;

        if (!e.occurredAt.isBefore(currentMonthStart) &&
            e.occurredAt.year == now.year &&
            e.occurredAt.month == now.month) {
          monthlyExpenses += amountInUserCurrency;
        }

        final bucketKey = DateTime(e.occurredAt.year, e.occurredAt.month, 1);
        if (monthBuckets.containsKey(bucketKey)) {
          monthBuckets[bucketKey] =
              (monthBuckets[bucketKey] ?? 0) + amountInUserCurrency;
        }

        final cat = categoryMap[e.categoryId];
        final groupName = cat?.parentGroup ?? 'Other';
        groupTotals[groupName] =
            (groupTotals[groupName] ?? 0) + amountInUserCurrency;
      }

      final totalTripsCount = allTrips.length;
      final activeTripsCount =
          allTrips.where((t) => t.status == 'Ongoing').length;
      final completedTripsCount =
          allTrips.where((t) => t.status == 'Completed').length;

      final nonCancelledTrips =
          allTrips.where((t) => t.status != 'Cancelled').length;
      final averageCostPerTrip =
          nonCancelledTrips > 0 ? totalExpenses / nonCancelledTrips : 0.0;

      final upcomingTripsList = allTrips
          .where((t) => t.status == 'Upcoming' || t.status == 'Planning' || t.status == 'Ongoing')
          .take(5)
          .map(
            (t) => TripWithSpent(
              trip: t,
              actualSpent: spentByTrip[t.id] ?? 0.0,
            ),
          )
          .toList();

      final recentTx = <ExpenseWithMeta>[];
      for (final e in allExpenses.take(8)) {
        final cat = categoryMap[e.categoryId];
        final trip = tripMap[e.tripId];
        if (cat != null && trip != null) {
          recentTx.add(
            ExpenseWithMeta(
              expense: e,
              category: cat,
              tripName: trip.name,
              tripCurrency: trip.currencyCode,
            ),
          );
        }
      }

      final monthlyPoints = monthBuckets.entries
          .map((entry) => MonthlySpendingPoint(month: entry.key, amount: entry.value))
          .toList();

      const groupColorMap = {
        'Transport': 0xFF2B4EFF,
        'Accommodation': 0xFF7C3AED,
        'Food & Dining': 0xFF14B8A6,
        'Sightseeing': 0xFFF59E0B,
        'Shopping': 0xFFEC4899,
        'Other': 0xFF64748B,
      };

      final categorySlices = groupTotals.entries
          .where((entry) => entry.value > 0)
          .map(
            (entry) => CategorySpendingSlice(
              parentGroup: entry.key,
              amount: entry.value,
              colorHex: groupColorMap[entry.key] ?? 0xFF64748B,
              percentage: totalExpenses > 0 ? (entry.value / totalExpenses) * 100 : 0,
            ),
          )
          .toList()
        ..sort((a, b) => b.amount.compareTo(a.amount));

      return DashboardSummary(
        totalTrips: totalTripsCount,
        activeTrips: activeTripsCount,
        completedTrips: completedTripsCount,
        totalTravelExpenses: totalExpenses,
        monthlyTravelExpenses: monthlyExpenses,
        averageCostPerTrip: averageCostPerTrip,
        upcomingTrips: upcomingTripsList,
        recentTransactions: recentTx,
        monthlySpending: monthlyPoints,
        categoryBreakdown: categorySlices,
        currencyCode: currencyCode,
      );
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'tripledger.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
