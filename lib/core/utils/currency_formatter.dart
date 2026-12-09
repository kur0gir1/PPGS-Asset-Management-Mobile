import 'package:intl/intl.dart';

final NumberFormat _phpFormat = NumberFormat.currency(
  locale: 'en_PH',
  symbol: '₱',
  decimalDigits: 2,
);

String formatPhpCurrency(num? value) {
  if (value == null || !value.isFinite) return '₱0.00';
  return _phpFormat.format(value);
}

String formatPhpCurrencyFromDynamic(Object? value) {
  if (value == null) return '₱0.00';
  final num? parsed = value is num ? value : num.tryParse(value.toString().trim());
  return formatPhpCurrency(parsed);
}
