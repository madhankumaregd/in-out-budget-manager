import 'package:intl/intl.dart';

class CurrencyFormatter {
  static final NumberFormat _inrFormatter = NumberFormat('#,##,##0.00', 'en_IN');

  static String format(
    double amount, {
    String? symbol,
    String? currency,
  }) {
    final effectiveSymbol = symbol ?? currency ?? '₹';
    final prefix = amount < 0 ? '-' : '';
    return '$prefix$effectiveSymbol${_inrFormatter.format(amount.abs())}';
  }

  static String formatCompact(
    double amount, {
    String? symbol,
    String? currency,
  }) {
    final effectiveSymbol = symbol ?? currency ?? '₹';
    final prefix = amount < 0 ? '-' : '';
    final absVal = amount.abs();
    if (absVal >= 10000000) {
      return '$prefix$effectiveSymbol${(absVal / 10000000).toStringAsFixed(1)}Cr';
    } else if (absVal >= 100000) {
      return '$prefix$effectiveSymbol${(absVal / 100000).toStringAsFixed(1)}L';
    } else if (absVal >= 1000) {
      return '$prefix$effectiveSymbol${(absVal / 1000).toStringAsFixed(1)}K';
    }
    return '$prefix$effectiveSymbol${absVal.toStringAsFixed(0)}';
  }

  static String compact(
    double amount, {
    String? symbol,
    String? currency,
  }) =>
      formatCompact(amount, symbol: symbol, currency: currency);
}
