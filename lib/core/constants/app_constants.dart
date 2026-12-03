import 'package:flutter/material.dart';

/// Supported currencies with symbol, name, and fallback INR conversion rate.
class CurrencySpec {
  const CurrencySpec({
    required this.code,
    required this.symbol,
    required this.name,
    required this.defaultRateToInr,
  });

  final String code;
  final String symbol;
  final String name;
  final double defaultRateToInr;
}

abstract final class AppConstants {
  static const String appName = 'TripLedger';
  static const String appVersion = '1.0.0';
  static const String defaultCurrencyCode = 'INR';
  static const String defaultLanguageCode = 'en';

  static const List<CurrencySpec> supportedCurrencies = [
    CurrencySpec(code: 'INR', symbol: '₹', name: 'Indian Rupee', defaultRateToInr: 1.0),
    CurrencySpec(code: 'USD', symbol: '\$', name: 'US Dollar', defaultRateToInr: 84.5),
    CurrencySpec(code: 'EUR', symbol: '€', name: 'Euro', defaultRateToInr: 90.0),
    CurrencySpec(code: 'GBP', symbol: '£', name: 'British Pound', defaultRateToInr: 107.0),
    CurrencySpec(code: 'NPR', symbol: 'रू', name: 'Nepalese Rupee', defaultRateToInr: 0.625),
    CurrencySpec(code: 'BDT', symbol: '৳', name: 'Bangladeshi Taka', defaultRateToInr: 0.71),
    CurrencySpec(code: 'THB', symbol: '฿', name: 'Thai Baht', defaultRateToInr: 2.45),
    CurrencySpec(code: 'SGD', symbol: 'S\$', name: 'Singapore Dollar', defaultRateToInr: 63.0),
    CurrencySpec(code: 'AED', symbol: 'د.إ', name: 'UAE Dirham', defaultRateToInr: 23.0),
  ];

  static const List<String> tripTypes = [
    'Family Trip',
    'Couple Trip',
    'Solo Trip',
    'Friends Trip',
    'Business Trip',
    'Road Trip',
    'Pilgrimage',
    'Adventure Trip',
    'International Trip',
    'Custom Trip',
  ];

  static const List<String> tripStatuses = [
    'Planning',
    'Upcoming',
    'Ongoing',
    'Completed',
    'Cancelled',
  ];

  static const List<String> paymentMethods = [
    'UPI',
    'Cash',
    'Debit Card',
    'Credit Card',
    'Net Banking',
    'FASTag',
    'Other',
  ];

  static const List<String> vehicleTypes = [
    'Car',
    'SUV',
    'Bike',
    'Scooter',
    'Other',
  ];

  static const List<String> fuelTypes = [
    'Petrol',
    'Diesel',
    'CNG',
    'Electric',
    'Hybrid',
  ];

  static const List<String> publicTransportCategories = [
    'Train',
    'Bus',
    'Local Bus',
    'Metro',
    'Auto',
    'Toto / E-Rickshaw',
    'Taxi',
    'Cab',
    'Uber',
    'Ola',
    'Rapido',
    'Ferry',
    'Boat',
    'Ropeway',
    'Shared Jeep',
    'Rental Car',
    'Bike Rental',
    'Flight',
    'Other',
  ];

  static const List<String> privateVehicleExpenseTypes = [
    'Private Drive Leg',
    'Parking',
    'Maintenance',
    'Servicing',
    'Tyre',
    'Vehicle Cleaning',
    'Roadside Assistance',
    'Other Vehicle Expenses',
  ];

  static const List<String> tollPaymentModes = [
    'FASTag',
    'Cash',
    'UPI',
    'Debit Card',
    'Credit Card',
    'Annual Pass',
  ];

  static const List<String> tollPassTypes = [
    'Regular',
    'Annual Pass',
  ];

  static const List<String> splitTypes = [
    'Equally',
    'Individually',
    'Custom Amount',
    'Percentage Based',
  ];
}

/// Seed data definition for default nested expense categories.
class DefaultCategorySeed {
  const DefaultCategorySeed({
    required this.id,
    required this.parentGroup,
    required this.name,
    required this.iconKey,
    required this.colorHex,
  });

  final String id;
  final String parentGroup;
  final String name;
  final String iconKey;
  final int colorHex;
}

abstract final class DefaultCategories {
  static const List<String> parentGroups = [
    'Transport',
    'Accommodation',
    'Food & Dining',
    'Sightseeing',
    'Shopping',
    'Other',
  ];

  static const List<DefaultCategorySeed> all = [
    // Transport
    DefaultCategorySeed(id: 'cat_transport_fuel', parentGroup: 'Transport', name: 'Fuel', iconKey: 'local_gas_station', colorHex: 0xFF2B4EFF),
    DefaultCategorySeed(id: 'cat_transport_toll', parentGroup: 'Transport', name: 'Toll', iconKey: 'toll', colorHex: 0xFF3B82F6),
    DefaultCategorySeed(id: 'cat_transport_parking', parentGroup: 'Transport', name: 'Parking', iconKey: 'local_parking', colorHex: 0xFF1D4ED8),
    DefaultCategorySeed(id: 'cat_transport_train', parentGroup: 'Transport', name: 'Train', iconKey: 'train', colorHex: 0xFF2563EB),
    DefaultCategorySeed(id: 'cat_transport_bus', parentGroup: 'Transport', name: 'Bus', iconKey: 'directions_bus', colorHex: 0xFF0284C7),
    DefaultCategorySeed(id: 'cat_transport_taxi', parentGroup: 'Transport', name: 'Taxi', iconKey: 'local_taxi', colorHex: 0xFF0EA5E9),
    DefaultCategorySeed(id: 'cat_transport_auto', parentGroup: 'Transport', name: 'Auto', iconKey: 'electric_rickshaw', colorHex: 0xFF06B6D4),
    DefaultCategorySeed(id: 'cat_transport_metro', parentGroup: 'Transport', name: 'Metro', iconKey: 'subway', colorHex: 0xFF4F46E5),
    DefaultCategorySeed(id: 'cat_transport_flight', parentGroup: 'Transport', name: 'Flight', iconKey: 'flight', colorHex: 0xFF6366F1),
    DefaultCategorySeed(id: 'cat_transport_bike_rental', parentGroup: 'Transport', name: 'Bike Rental', iconKey: 'two_wheeler', colorHex: 0xFF4338CA),
    DefaultCategorySeed(id: 'cat_transport_car_rental', parentGroup: 'Transport', name: 'Car Rental', iconKey: 'directions_car', colorHex: 0xFF1E40AF),

    // Accommodation
    DefaultCategorySeed(id: 'cat_accom_hotel', parentGroup: 'Accommodation', name: 'Hotel', iconKey: 'hotel', colorHex: 0xFF7C3AED),
    DefaultCategorySeed(id: 'cat_accom_homestay', parentGroup: 'Accommodation', name: 'Homestay', iconKey: 'home_work', colorHex: 0xFF8B5CF6),
    DefaultCategorySeed(id: 'cat_accom_resort', parentGroup: 'Accommodation', name: 'Resort', iconKey: 'villa', colorHex: 0xFF9333EA),
    DefaultCategorySeed(id: 'cat_accom_guesthouse', parentGroup: 'Accommodation', name: 'Guest House', iconKey: 'bedroom_parent', colorHex: 0xFFA855F7),
    DefaultCategorySeed(id: 'cat_accom_camp', parentGroup: 'Accommodation', name: 'Camp', iconKey: 'cabin', colorHex: 0xFF6D28D9),
    DefaultCategorySeed(id: 'cat_accom_booking', parentGroup: 'Accommodation', name: 'Booking Charges', iconKey: 'receipt_long', colorHex: 0xFF5B21B6),

    // Food & Dining
    DefaultCategorySeed(id: 'cat_food_breakfast', parentGroup: 'Food & Dining', name: 'Breakfast', iconKey: 'free_breakfast', colorHex: 0xFF0D9488),
    DefaultCategorySeed(id: 'cat_food_lunch', parentGroup: 'Food & Dining', name: 'Lunch', iconKey: 'lunch_dining', colorHex: 0xFF14B8A6),
    DefaultCategorySeed(id: 'cat_food_dinner', parentGroup: 'Food & Dining', name: 'Dinner', iconKey: 'dinner_dining', colorHex: 0xFF10B981),
    DefaultCategorySeed(id: 'cat_food_snacks', parentGroup: 'Food & Dining', name: 'Snacks', iconKey: 'fastfood', colorHex: 0xFF059669),
    DefaultCategorySeed(id: 'cat_food_tea_coffee', parentGroup: 'Food & Dining', name: 'Tea / Coffee', iconKey: 'local_cafe', colorHex: 0xFF0F766E),
    DefaultCategorySeed(id: 'cat_food_restaurant', parentGroup: 'Food & Dining', name: 'Restaurant', iconKey: 'restaurant', colorHex: 0xFF047857),
    DefaultCategorySeed(id: 'cat_food_street', parentGroup: 'Food & Dining', name: 'Street Food', iconKey: 'ramen_dining', colorHex: 0xFF34D399),
    DefaultCategorySeed(id: 'cat_food_water', parentGroup: 'Food & Dining', name: 'Water', iconKey: 'water_drop', colorHex: 0xFF2DD4BF),

    // Sightseeing
    DefaultCategorySeed(id: 'cat_sight_tickets', parentGroup: 'Sightseeing', name: 'Entry Tickets', iconKey: 'confirmation_number', colorHex: 0xFFF59E0B),
    DefaultCategorySeed(id: 'cat_sight_museum', parentGroup: 'Sightseeing', name: 'Museum', iconKey: 'museum', colorHex: 0xFFD97706),
    DefaultCategorySeed(id: 'cat_sight_zoo', parentGroup: 'Sightseeing', name: 'Zoo', iconKey: 'pets', colorHex: 0xFFB45309),
    DefaultCategorySeed(id: 'cat_sight_park', parentGroup: 'Sightseeing', name: 'Park', iconKey: 'park', colorHex: 0xFFEAB308),
    DefaultCategorySeed(id: 'cat_sight_attraction', parentGroup: 'Sightseeing', name: 'Tourist Attraction', iconKey: 'attractions', colorHex: 0xFFFBBF24),
    DefaultCategorySeed(id: 'cat_sight_adventure', parentGroup: 'Sightseeing', name: 'Adventure Activities', iconKey: 'paragliding', colorHex: 0xFFF97316),
    DefaultCategorySeed(id: 'cat_sight_boating', parentGroup: 'Sightseeing', name: 'Boating', iconKey: 'sailing', colorHex: 0xFFEA580C),
    DefaultCategorySeed(id: 'cat_sight_guide', parentGroup: 'Sightseeing', name: 'Guide Charges', iconKey: 'tour', colorHex: 0xFFCA8A04),

    // Shopping
    DefaultCategorySeed(id: 'cat_shop_clothes', parentGroup: 'Shopping', name: 'Clothes', iconKey: 'checkroom', colorHex: 0xFFEC4899),
    DefaultCategorySeed(id: 'cat_shop_gifts', parentGroup: 'Shopping', name: 'Gifts', iconKey: 'card_giftcard', colorHex: 0xFFDB2777),
    DefaultCategorySeed(id: 'cat_shop_souvenirs', parentGroup: 'Shopping', name: 'Souvenirs', iconKey: 'storefront', colorHex: 0xFFF43F5E),
    DefaultCategorySeed(id: 'cat_shop_local', parentGroup: 'Shopping', name: 'Local Products', iconKey: 'shopping_bag', colorHex: 0xFFE11D48),
    DefaultCategorySeed(id: 'cat_shop_personal', parentGroup: 'Shopping', name: 'Personal Shopping', iconKey: 'shopping_cart', colorHex: 0xFFBE185D),

    // Other
    DefaultCategorySeed(id: 'cat_other_medical', parentGroup: 'Other', name: 'Medical', iconKey: 'medical_services', colorHex: 0xFFEF4444),
    DefaultCategorySeed(id: 'cat_other_emergency', parentGroup: 'Other', name: 'Emergency', iconKey: 'emergency', colorHex: 0xFFDC2626),
    DefaultCategorySeed(id: 'cat_other_recharge', parentGroup: 'Other', name: 'Mobile Recharge', iconKey: 'smartphone', colorHex: 0xFF64748B),
    DefaultCategorySeed(id: 'cat_other_internet', parentGroup: 'Other', name: 'Internet', iconKey: 'wifi', colorHex: 0xFF475569),
    DefaultCategorySeed(id: 'cat_other_photo', parentGroup: 'Other', name: 'Photography', iconKey: 'camera_alt', colorHex: 0xFF334155),
    DefaultCategorySeed(id: 'cat_other_insurance', parentGroup: 'Other', name: 'Travel Insurance', iconKey: 'verified_user', colorHex: 0xFF0284C7),
    DefaultCategorySeed(id: 'cat_other_misc', parentGroup: 'Other', name: 'Miscellaneous', iconKey: 'category', colorHex: 0xFF6B7280),
  ];

  static const List<String> selectableIconKeys = [
    'directions_car',
    'local_gas_station',
    'train',
    'flight',
    'hotel',
    'restaurant',
    'local_cafe',
    'confirmation_number',
    'shopping_bag',
    'medical_services',
    'camera_alt',
    'beach_access',
    'hiking',
    'celebration',
    'spa',
    'work',
    'pets',
    'category',
  ];

  static const List<int> selectableColors = [
    0xFF2B4EFF,
    0xFF7C3AED,
    0xFF0D9488,
    0xFF10B981,
    0xFFF59E0B,
    0xFFF43F5E,
    0xFFEC4899,
    0xFF0284C7,
    0xFF6366F1,
    0xFF64748B,
  ];

  static IconData resolveIcon(String key) {
    return switch (key) {
      'beach_access' => Icons.beach_access_rounded,
      'hiking' => Icons.hiking_rounded,
      'celebration' => Icons.celebration_rounded,
      'spa' => Icons.spa_rounded,
      'work' => Icons.work_rounded,
      'local_gas_station' => Icons.local_gas_station_rounded,
      'toll' => Icons.toll_rounded,
      'local_parking' => Icons.local_parking_rounded,
      'train' => Icons.train_rounded,
      'directions_bus' => Icons.directions_bus_rounded,
      'local_taxi' => Icons.local_taxi_rounded,
      'electric_rickshaw' => Icons.electric_rickshaw_rounded,
      'subway' => Icons.subway_rounded,
      'flight' => Icons.flight_takeoff_rounded,
      'two_wheeler' => Icons.two_wheeler_rounded,
      'directions_car' => Icons.directions_car_rounded,
      'hotel' => Icons.hotel_rounded,
      'home_work' => Icons.home_work_rounded,
      'villa' => Icons.villa_rounded,
      'bedroom_parent' => Icons.bedroom_parent_rounded,
      'cabin' => Icons.cabin_rounded,
      'receipt_long' => Icons.receipt_long_rounded,
      'free_breakfast' => Icons.free_breakfast_rounded,
      'lunch_dining' => Icons.lunch_dining_rounded,
      'dinner_dining' => Icons.dinner_dining_rounded,
      'fastfood' => Icons.fastfood_rounded,
      'local_cafe' => Icons.local_cafe_rounded,
      'restaurant' => Icons.restaurant_rounded,
      'ramen_dining' => Icons.ramen_dining_rounded,
      'water_drop' => Icons.water_drop_rounded,
      'confirmation_number' => Icons.confirmation_number_rounded,
      'museum' => Icons.museum_rounded,
      'pets' => Icons.pets_rounded,
      'park' => Icons.park_rounded,
      'attractions' => Icons.attractions_rounded,
      'paragliding' => Icons.paragliding_rounded,
      'sailing' => Icons.sailing_rounded,
      'tour' => Icons.tour_rounded,
      'checkroom' => Icons.checkroom_rounded,
      'card_giftcard' => Icons.card_giftcard_rounded,
      'storefront' => Icons.storefront_rounded,
      'shopping_bag' => Icons.shopping_bag_rounded,
      'shopping_cart' => Icons.shopping_cart_rounded,
      'medical_services' => Icons.medical_services_rounded,
      'emergency' => Icons.emergency_rounded,
      'smartphone' => Icons.smartphone_rounded,
      'wifi' => Icons.wifi_rounded,
      'camera_alt' => Icons.camera_alt_rounded,
      'verified_user' => Icons.verified_user_rounded,
      _ => Icons.category_rounded,
    };
  }

  static String resolveTransportExpenseCategoryId(String transportCategory) {
    return switch (transportCategory) {
      'Fuel' => 'cat_transport_fuel',
      'Toll' => 'cat_transport_toll',
      'Parking' => 'cat_transport_parking',
      'Train' => 'cat_transport_train',
      'Bus' || 'Local Bus' => 'cat_transport_bus',
      'Metro' => 'cat_transport_metro',
      'Auto' || 'Toto / E-Rickshaw' => 'cat_transport_auto',
      'Flight' => 'cat_transport_flight',
      'Bike Rental' => 'cat_transport_bike_rental',
      'Rental Car' ||
      'Private Drive Leg' ||
      'Maintenance' ||
      'Servicing' ||
      'Tyre' ||
      'Vehicle Cleaning' ||
      'Roadside Assistance' ||
      'Other Vehicle Expenses' => 'cat_transport_car_rental',
      _ => 'cat_transport_taxi',
    };
  }
}
