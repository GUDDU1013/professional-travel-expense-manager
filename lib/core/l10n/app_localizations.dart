import 'package:flutter/material.dart';

/// Offline-first multi-language localization supporting English, Bengali, and Hindi.
class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        const AppLocalizations(Locale('en'));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  String t(String key) {
    final code = locale.languageCode;
    return _localizedValues[code]?[key] ??
        _localizedValues['en']?[key] ??
        key;
  }

  static const Map<String, String> languageNames = {
    'en': 'English',
    'bn': 'বাংলা (Bengali)',
    'hi': 'हिन्दी (Hindi)',
  };

  static const Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'app_name': 'TripLedger',
      'nav_home': 'Home',
      'nav_trips': 'My Trips',
      'nav_analytics': 'Analytics',
      'nav_profile': 'Profile',
      'welcome_back': 'Welcome back',
      'new_trip': 'New Trip',
      'offline_overview': 'Offline Financial Overview',
      'total_travel_spending': 'Total Travel Spending',
      'this_month': 'This Month',
      'active_trips': 'Active Trips',
      'completed': 'Completed',
      'total_trips': 'Total Trips',
      'avg_cost_trip': 'Avg Cost / Trip',
      'completed_trips': 'Completed Trips',
      'upcoming_active_trips': 'Upcoming & Active Trips',
      'plan_budgets_route': 'Plan budgets & track every route',
      'view_all': 'View All',
      'recent_transactions': 'Recent Transactions',
      'latest_expenses': 'Latest travel expenses across trips',
      'add_expense': '+ Add Expense',
      'no_trips_planned': 'No Trips Planned Yet',
      'create_first_trip_sub':
          'Create your first trip to unlock budgets, transport & fuel tracking, and smart expense analytics.',
      'create_new_trip': 'Create New Trip',
      'no_transactions_yet': 'No Transactions Yet',
      'no_transactions_sub':
          'Every fuel refill, toll, hotel, meal, and ticket you log will appear here in real time.',
      'log_first_expense': 'Log First Expense',
      'my_trips_title': 'My Trips',
      'analytics_title': 'Analytics & Insights',
      'profile_settings': 'Profile & Settings',
      'preferences': 'Preferences & Customization',
      'default_currency': 'Default Currency',
      'language': 'Language',
      'appearance': 'Appearance',
      'exchange_rates': 'Exchange Rates',
      'expense_categories': 'Expense Categories',
      'my_vehicles': 'My Vehicles Garage',
      'annual_passes': 'Annual Toll Passes',
      'notifications_alerts': 'Budget Alert Notifications',
      'security_privacy': 'Security & Privacy',
      'app_lock': 'App Lock (PIN / Biometric)',
      'backup_restore': 'Backup & Restore',
      'export_backup': 'Export Full Backup (JSON)',
      'restore_backup': 'Restore From Backup',
      'clear_all_data': 'Clear All Trip Data',
      'privacy_policy': 'Privacy & Offline Data Safety',
      'plan_features': 'Plan & Pro Features',
      'help_support': 'Help & Support',
      'about_app': 'About TripLedger',
      'storage_architecture': 'Storage & Architecture',
      'notifications': 'Notifications & Alerts',
      'mark_all_read': 'Mark All Read',
      'no_notifications': 'No Alerts Yet',
      'no_notifications_sub':
          'Budget 80% warnings and 100% overrun alerts will appear here automatically.',
      'tab_overview': 'Overview',
      'tab_expenses': 'Expenses',
      'tab_transport': 'Transport',
      'tab_budget': 'Budget',
      'tab_itinerary': 'Itinerary',
      'tab_travellers': 'Travellers',
      'tab_reports': 'Reports',
      'unlock_app': 'Unlock TripLedger',
      'enter_pin': 'Enter 4-digit PIN',
      'use_biometric': 'Use Biometric',
    },
    'bn': {
      'app_name': 'TripLedger',
      'nav_home': 'হোম',
      'nav_trips': 'আমার ট্রিপ',
      'nav_analytics': 'বিশ্লেষণ',
      'nav_profile': 'প্রোফাইল',
      'welcome_back': 'স্বাগতম',
      'new_trip': 'নতুন ট্রিপ',
      'offline_overview': 'অফলাইন আর্থিক সারসংক্ষেপ',
      'total_travel_spending': 'মোট ভ্রমণ খরচ',
      'this_month': 'এই মাসে',
      'active_trips': 'চলমান ট্রিপ',
      'completed': 'সম্পন্ন',
      'total_trips': 'মোট ট্রিপ',
      'avg_cost_trip': 'গড় খরচ / ট্রিপ',
      'completed_trips': 'সম্পন্ন ট্রিপ',
      'upcoming_active_trips': 'আসন্ন ও চলমান ট্রিপ',
      'plan_budgets_route': 'বাজেট পরিকল্পনা ও রুট ট্র্যাক করুন',
      'view_all': 'সব দেখুন',
      'recent_transactions': 'সাম্প্রতিক লেনদেন',
      'latest_expenses': 'সর্বশেষ ভ্রমণ খরচসমূহ',
      'add_expense': '+ খরচ যোগ করুন',
      'no_trips_planned': 'এখনো কোনো ট্রিপ নেই',
      'create_first_trip_sub':
          'বাজেট, ট্রান্সপোর্ট, ফুয়েল ও অ্যানালিটিক্স শুরু করতে প্রথম ট্রিপ তৈরি করুন।',
      'create_new_trip': 'নতুন ট্রিপ তৈরি করুন',
      'no_transactions_yet': 'এখনো কোনো খরচ নেই',
      'no_transactions_sub':
          'আপনার প্রতিটি ফুয়েল, টোল, হোটেল, খাবার ও টিকিটের হিসাব এখানে দেখাবে।',
      'log_first_expense': 'প্রথম খরচ যোগ করুন',
      'my_trips_title': 'আমার ট্রিপ',
      'analytics_title': 'খরচের বিশ্লেষণ',
      'profile_settings': 'প্রোফাইল ও সেটিংস',
      'preferences': 'পছন্দ ও কাস্টমাইজেশন',
      'default_currency': 'ডিফল্ট মুদ্রা',
      'language': 'ভাষা (Language)',
      'appearance': 'থিম (Light / Dark)',
      'exchange_rates': 'মুদ্রা বিনিময় হার',
      'expense_categories': 'খরচের ক্যাটাগরি',
      'my_vehicles': 'আমার গাড়ি ও বাইক',
      'annual_passes': 'বার্ষিক টোল পাস',
      'notifications_alerts': 'বাজেট সতর্কতা নোটিফিকেশন',
      'security_privacy': 'নিরাপত্তা ও গোপনীয়তা',
      'app_lock': 'অ্যাপ লক (PIN / ফিঙ্গারপ্রিন্ট)',
      'backup_restore': 'ব্যাকআপ ও রিস্টোর',
      'export_backup': 'সম্পূর্ণ ব্যাকআপ এক্সপোর্ট (JSON)',
      'restore_backup': 'ব্যাকআপ থেকে রিস্টোর',
      'clear_all_data': 'সব ট্রিপ ডেটা মুছুন',
      'privacy_policy': 'প্রাইভেসি ও অফলাইন ডেটা নিরাপত্তা',
      'plan_features': 'প্ল্যান ও প্রো ফিচার',
      'help_support': 'সাহায্য ও সহায়তা',
      'about_app': 'TripLedger সম্পর্কে',
      'storage_architecture': 'স্টোরেজ ও আর্কিটেকচার',
      'notifications': 'নোটিফিকেশন ও সতর্কতা',
      'mark_all_read': 'সব পড়া হয়েছে',
      'no_notifications': 'কোনো সতর্কতা নেই',
      'no_notifications_sub':
          'বাজেটের ৮০% সতর্কতা ও ১০০% ওভাররান এলার্ট এখানে স্বয়ংক্রিয়ভাবে দেখাবে।',
      'tab_overview': 'ওভারভিউ',
      'tab_expenses': 'খরচ',
      'tab_transport': 'যাতায়াত',
      'tab_budget': 'বাজেট',
      'tab_itinerary': 'ভ্রমণসূচি',
      'tab_travellers': 'ভ্রমণসঙ্গী',
      'tab_reports': 'রিপোর্ট',
      'unlock_app': 'TripLedger আনলক করুন',
      'enter_pin': '৪ সংখ্যার পিন দিন',
      'use_biometric': 'ফিঙ্গারপ্রিন্ট ব্যবহার করুন',
    },
    'hi': {
      'app_name': 'TripLedger',
      'nav_home': 'होम',
      'nav_trips': 'मेरी यात्राएं',
      'nav_analytics': 'एनालिटिक्स',
      'nav_profile': 'प्रोफ़ाइल',
      'welcome_back': 'स्वागत है',
      'new_trip': 'नई ट्रिप',
      'offline_overview': 'ऑफ़लाइन वित्तीय सारांश',
      'total_travel_spending': 'कुल यात्रा खर्च',
      'this_month': 'इस महीने',
      'active_trips': 'सक्रिय ट्रिप्स',
      'completed': 'पूर्ण',
      'total_trips': 'कुल ट्रिप्स',
      'avg_cost_trip': 'औसत खर्च / ट्रिप',
      'completed_trips': 'पूर्ण ट्रिप्स',
      'upcoming_active_trips': 'आगामी और सक्रिय ट्रिप्स',
      'plan_budgets_route': 'बजट बनाएं और हर रूट ट्रैक करें',
      'view_all': 'सभी देखें',
      'recent_transactions': 'हाल के लेनदेन',
      'latest_expenses': 'ताज़ा यात्रा खर्च',
      'add_expense': '+ खर्च जोड़ें',
      'no_trips_planned': 'अभी कोई ट्रिप नहीं है',
      'create_first_trip_sub':
          'बजट, ट्रांसपोर्ट, ईंधन और एनालिटिक्स के लिए अपनी पहली ट्रिप बनाएं।',
      'create_new_trip': 'नई ट्रिप बनाएं',
      'no_transactions_yet': 'अभी कोई खर्च नहीं है',
      'no_transactions_sub':
          'आपके ईंधन, टोल, होटल, भोजन और टिकट के सभी खर्च यहां दिखेंगे।',
      'log_first_expense': 'पहला खर्च जोड़ें',
      'my_trips_title': 'मेरी यात्राएं',
      'analytics_title': 'एनालिटिक्स',
      'profile_settings': 'प्रोफ़ाइल और सेटिंग्स',
      'preferences': 'प्राथमिकताएं और कस्टमाइज़ेशन',
      'default_currency': 'डिफ़ॉल्ट मुद्रा',
      'language': 'भाषा (Language)',
      'appearance': 'थीम (Light / Dark)',
      'exchange_rates': 'मुद्रा विनिमय दरें',
      'expense_categories': 'खर्च श्रेणियां',
      'my_vehicles': 'मेरे वाहन',
      'annual_passes': 'वार्षिक टोल पास',
      'notifications_alerts': 'बजट अलर्ट नोटिफिकेशन',
      'security_privacy': 'सुरक्षा और गोपनीयता',
      'app_lock': 'ऐप लॉक (PIN / बायोमेट्रिक)',
      'backup_restore': 'बैकअप और रीस्टोर',
      'export_backup': 'पूर्ण बैकअप एक्सपोर्ट (JSON)',
      'restore_backup': 'बैकअप से रीस्टोर करें',
      'clear_all_data': 'सभी ट्रिप डेटा मिटाएं',
      'privacy_policy': 'गोपनीयता और ऑफ़लाइन डेटा सुरक्षा',
      'plan_features': 'प्लान और प्रो फीचर्स',
      'help_support': 'सहायता और सपोर्ट',
      'about_app': 'TripLedger के बारे में',
      'storage_architecture': 'स्टोरेज और आर्किटेक्चर',
      'notifications': 'नोटिफिकेशन और अलर्ट',
      'mark_all_read': 'सभी पढ़ा हुआ चिह्नित करें',
      'no_notifications': 'कोई अलर्ट नहीं',
      'no_notifications_sub':
          'बजट 80% चेतावनी और 100% ओवररन अलर्ट यहां अपने आप दिखेंगे।',
      'tab_overview': 'सारांश',
      'tab_expenses': 'खर्च',
      'tab_transport': 'यातायात',
      'tab_budget': 'बजट',
      'tab_itinerary': 'यात्रा कार्यक्रम',
      'tab_travellers': 'यात्री',
      'tab_reports': 'रिपोर्ट्स',
      'unlock_app': 'TripLedger अनलॉक करें',
      'enter_pin': '4 अंकों का पिन दर्ज करें',
      'use_biometric': 'बायोमेट्रिक का उपयोग करें',
    },
  };
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      ['en', 'bn', 'hi'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
  String tr(String key) => l10n.t(key);
}
