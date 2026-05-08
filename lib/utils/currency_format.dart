// lib/utils/currency_format.dart

import 'package:intl/intl.dart';

/// Formats amounts as `P 1,234.56` with thousands separators.
String formatPhp(num value, {int fractionDigits = 2}) {
  final decimals = fractionDigits < 0 ? 0 : fractionDigits;
  final formatter = NumberFormat.currency(
    locale: 'en_US',
    symbol: 'P ',
    decimalDigits: decimals,
  );
  return formatter.format(value);
}
