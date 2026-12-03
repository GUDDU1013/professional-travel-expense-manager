import 'package:drift/drift.dart';

/// User profile & app preferences (supports future multi-user isolation).
class Users extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get email => text().nullable()();
  TextColumn get photoPath => text().nullable()();
  TextColumn get defaultCurrency => text().withDefault(const Constant('INR'))();
  TextColumn get preferredLanguage => text().withDefault(const Constant('en'))();
  TextColumn get themeMode => text().withDefault(const Constant('system'))();
  BoolColumn get appLockEnabled => boolean().withDefault(const Constant(false))();
  BoolColumn get budgetAlertsEnabled => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Master trip entity.
class Trips extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get name => text().withLength(min: 1, max: 140)();
  TextColumn get startingLocation => text()();
  TextColumn get destination => text()();
  TextColumn get additionalDestinationsJson => text().withDefault(const Constant('[]'))();
  DateTimeColumn get departureDate => dateTime()();
  DateTimeColumn get returnDate => dateTime()();
  IntColumn get travellerCount => integer().withDefault(const Constant(1))();
  TextColumn get tripType => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get coverImagePath => text().nullable()();
  RealColumn get plannedBudget => real().withDefault(const Constant(0.0))();
  TextColumn get currencyCode => text().withDefault(const Constant('INR'))();
  TextColumn get status => text().withDefault(const Constant('Planning'))();
  BoolColumn get isGroupTrip => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant('localOnly'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Travellers participating in a trip (personal or group).
class TripMembers extends Table {
  TextColumn get id => text()();
  TextColumn get tripId => text().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get phoneOrEmail => text().nullable()();
  TextColumn get avatarColorHex => text().withDefault(const Constant('#2B4EFF'))();
  RealColumn get initialContribution => real().withDefault(const Constant(0.0))();
  BoolColumn get isSelf => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Private vehicle profiles (Car, SUV, Bike, Scooter, Other).
class Vehicles extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get name => text()();
  TextColumn get vehicleType => text()();
  TextColumn get registrationNumber => text().nullable()();
  TextColumn get fuelType => text()();
  RealColumn get mileage => real()();
  RealColumn get tankCapacity => real().withDefault(const Constant(0.0))();
  RealColumn get defaultStartOdometer => real().withDefault(const Constant(0.0))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Nested expense categories (6 parent groups + user custom categories).
class ExpenseCategories extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().nullable().references(Users, #id)();
  TextColumn get parentGroup => text()();
  TextColumn get name => text()();
  TextColumn get iconKey => text()();
  IntColumn get colorHex => integer()();
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Core expense ledger (manual entries + auto-linked transport/fuel/toll entries).
class Expenses extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get tripId => text().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get categoryId => text().references(ExpenseCategories, #id)();
  TextColumn get title => text()();
  RealColumn get amount => real()();
  RealColumn get originalAmount => real()();
  TextColumn get originalCurrency => text().withDefault(const Constant('INR'))();
  RealColumn get exchangeRate => real().withDefault(const Constant(1.0))();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get location => text().withDefault(const Constant(''))();
  TextColumn get paidByMemberId => text().nullable().references(TripMembers, #id, onDelete: KeyAction.setNull)();
  TextColumn get paymentMethod => text().withDefault(const Constant('UPI'))();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get splitType => text().withDefault(const Constant('Equally'))();
  TextColumn get sourceModule => text().withDefault(const Constant('manual'))();
  TextColumn get sourceRecordId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant('localOnly'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Per-member split allocation for a specific expense.
class ExpenseSplits extends Table {
  TextColumn get id => text()();
  TextColumn get expenseId => text().references(Expenses, #id, onDelete: KeyAction.cascade)();
  TextColumn get memberId => text().references(TripMembers, #id, onDelete: KeyAction.cascade)();
  RealColumn get shareAmount => real()();
  RealColumn get sharePercentage => real().withDefault(const Constant(0.0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Public, local, and mixed transport legs (also references private vehicle leg if chosen).
class TransportEntries extends Table {
  TextColumn get id => text()();
  TextColumn get tripId => text().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get expenseId => text().nullable().references(Expenses, #id, onDelete: KeyAction.setNull)();
  TextColumn get mode => text()(); // 'private' or 'public'
  TextColumn get category => text()();
  TextColumn get vehicleId => text().nullable().references(Vehicles, #id, onDelete: KeyAction.setNull)();
  TextColumn get fromLocation => text()();
  TextColumn get toLocation => text()();
  DateTimeColumn get travelDate => dateTime()();
  IntColumn get ticketCount => integer().withDefault(const Constant(1))();
  IntColumn get passengerCount => integer().withDefault(const Constant(1))();
  RealColumn get perPersonFare => real().withDefault(const Constant(0.0))();
  RealColumn get bookingCharges => real().withDefault(const Constant(0.0))();
  RealColumn get totalFare => real().withDefault(const Constant(0.0))();
  RealColumn get startOdometer => real().nullable()();
  RealColumn get endOdometer => real().nullable()();
  TextColumn get paymentMethod => text().withDefault(const Constant('UPI'))();
  TextColumn get bookingId => text().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Fuel refill entries for private vehicle trips.
class FuelEntries extends Table {
  TextColumn get id => text()();
  TextColumn get tripId => text().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get vehicleId => text().nullable().references(Vehicles, #id, onDelete: KeyAction.setNull)();
  TextColumn get expenseId => text().nullable().references(Expenses, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get location => text().withDefault(const Constant(''))();
  TextColumn get fuelStation => text().withDefault(const Constant(''))();
  RealColumn get quantityLitres => real()();
  RealColumn get pricePerLitre => real()();
  RealColumn get totalAmount => real()();
  RealColumn get odometerReading => real().nullable()();
  TextColumn get paymentMethod => text().withDefault(const Constant('UPI'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Annual toll pass purchase ledger (allocatable across one or more trips).
class AnnualTollPasses extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get passName => text()();
  RealColumn get purchaseCost => real()();
  DateTimeColumn get validFrom => dateTime()();
  DateTimeColumn get validTo => dateTime()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Allocation of an Annual Toll Pass cost onto specific trips.
class AnnualPassAllocations extends Table {
  TextColumn get id => text()();
  TextColumn get passId => text().references(AnnualTollPasses, #id, onDelete: KeyAction.cascade)();
  TextColumn get tripId => text().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get expenseId => text().nullable().references(Expenses, #id, onDelete: KeyAction.setNull)();
  RealColumn get allocatedAmount => real()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Toll plaza transactions (never auto-free; explicit pass eligibility tracking).
class TollEntries extends Table {
  TextColumn get id => text()();
  TextColumn get tripId => text().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get vehicleId => text().nullable().references(Vehicles, #id, onDelete: KeyAction.setNull)();
  TextColumn get expenseId => text().nullable().references(Expenses, #id, onDelete: KeyAction.setNull)();
  TextColumn get annualPassId => text().nullable().references(AnnualTollPasses, #id, onDelete: KeyAction.setNull)();
  TextColumn get plazaName => text()();
  RealColumn get amount => real()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get paymentMode => text().withDefault(const Constant('FASTag'))();
  TextColumn get tollPassType => text().withDefault(const Constant('Regular'))(); // 'Regular' or 'Annual Pass'
  BoolColumn get isEligibleForAnnualPass => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Overall & category-level budgets for a trip.
class Budgets extends Table {
  TextColumn get id => text()();
  TextColumn get tripId => text().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get categoryGroup => text().nullable()(); // null = overall trip budget
  RealColumn get plannedAmount => real()();
  RealColumn get dailyLimit => real().nullable()();
  BoolColumn get alertAt80 => boolean().withDefault(const Constant(true))();
  BoolColumn get alertAt100 => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Day-wise itinerary activities.
class DailyItineraries extends Table {
  TextColumn get id => text()();
  TextColumn get tripId => text().references(Trips, #id, onDelete: KeyAction.cascade)();
  IntColumn get dayNumber => integer()();
  DateTimeColumn get activityDate => dateTime()();
  TextColumn get timeLabel => text().withDefault(const Constant(''))();
  TextColumn get title => text()();
  TextColumn get location => text().withDefault(const Constant(''))();
  TextColumn get description => text().withDefault(const Constant(''))();
  RealColumn get estimatedCost => real().withDefault(const Constant(0.0))();
  RealColumn get actualCost => real().withDefault(const Constant(0.0))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Group trip settlement payments recorded between members.
class Settlements extends Table {
  TextColumn get id => text()();
  TextColumn get tripId => text().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get fromMemberId => text().references(TripMembers, #id, onDelete: KeyAction.cascade)();
  TextColumn get toMemberId => text().references(TripMembers, #id, onDelete: KeyAction.cascade)();
  RealColumn get amount => real()();
  TextColumn get paymentMethod => text().withDefault(const Constant('UPI'))();
  DateTimeColumn get settledAt => dateTime()();
  TextColumn get notes => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Receipts, bills, tickets, and OCR-ready metadata.
class Attachments extends Table {
  TextColumn get id => text()();
  TextColumn get ownerType => text()(); // 'expense', 'fuel', 'toll', 'transport'
  TextColumn get ownerId => text()();
  TextColumn get filePath => text()();
  TextColumn get fileType => text()(); // 'image' or 'pdf'
  TextColumn get ocrExtractedJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Offline exchange rates cache (manual override supported).
class CurrencyRates extends Table {
  TextColumn get currencyCode => text()();
  RealColumn get rateToInr => real()();
  BoolColumn get isManual => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {currencyCode};
}

/// In-app budget & trip alert notifications log.
class AppNotifications extends Table {
  TextColumn get id => text()();
  TextColumn get tripId => text().nullable().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get severity => text().withDefault(const Constant('info'))(); // 'info', 'warning', 'danger'
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
