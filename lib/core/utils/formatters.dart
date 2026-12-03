import 'package:intl/intl.dart';
import '../constants/app_constants.dart';

/// Utility formatters for Indian & international currencies, dates, and numbers.
abstract final class AppFormatters {
  static String currencySymbol(String currencyCode) {
    for (final spec in AppConstants.supportedCurrencies) {
      if (spec.code == currencyCode) return spec.symbol;
    }
    return currencyCode;
  }

  static String formatCurrency(
    double amount, {
    String currencyCode = AppConstants.defaultCurrencyCode,
    int decimalDigits = 0,
  }) {
    final symbol = currencySymbol(currencyCode);
    final locale = currencyCode == 'INR' ? 'en_IN' : 'en_US';
    final formatter = NumberFormat.currency(
      locale: locale,
      symbol: symbol,
      decimalDigits: decimalDigits,
    );
    return formatter.format(amount);
  }

  static String formatCompactCurrency(
    double amount, {
    String currencyCode = AppConstants.defaultCurrencyCode,
  }) {
    final symbol = currencySymbol(currencyCode);
    if (amount.abs() >= 10000000 && currencyCode == 'INR') {
      return '$symbol${(amount / 10000000).toStringAsFixed(1)}Cr';
    }
    if (amount.abs() >= 100000 && currencyCode == 'INR') {
      return '$symbol${(amount / 100000).toStringAsFixed(1)}L';
    }
    if (amount.abs() >= 1000) {
      return '$symbol${(amount / 1000).toStringAsFixed(1)}k';
    }
    return formatCurrency(amount, currencyCode: currencyCode);
  }

  static String formatDate(DateTime date) {
    return DateFormat('dd MMM yyyy').format(date);
  }

  static String formatShortDate(DateTime date) {
    return DateFormat('dd MMM').format(date);
  }

  static String formatDateTime(DateTime date) {
    return DateFormat('dd MMM, hh:mm a').format(date);
  }

  static String formatMonthYear(DateTime date) {
    return DateFormat('MMM yy').format(date);
  }
}
