import 'package:decimal/decimal.dart';

/// Money / quantity helpers. All amounts are [Decimal]; never `double`.
final Decimal d0 = Decimal.zero;
final Decimal d100 = Decimal.fromInt(100);
final Decimal d2 = Decimal.fromInt(2);

Decimal dec(Object? v) {
  if (v == null) return Decimal.zero;
  if (v is Decimal) return v;
  if (v is int) return Decimal.fromInt(v);
  return Decimal.tryParse(v.toString().trim().replaceAll(',', '')) ?? Decimal.zero;
}

Decimal? decOrNull(String? v) {
  if (v == null) return null;
  final t = v.trim().replaceAll(',', '');
  if (t.isEmpty) return null;
  return Decimal.tryParse(t);
}

/// Round half away from zero (half-up for positive values) to [scale] places.
Decimal roundHalfUp(Decimal value, [int scale = 2]) => value.round(scale: scale);

Decimal round2(Decimal v) => roundHalfUp(v, 2);

/// Exact division with enough precision for tax math.
Decimal divide(Decimal a, Decimal b, {int scale = 10}) => (a / b).toDecimal(scaleOnInfinitePrecision: scale);

Decimal sum(Iterable<Decimal> values) => values.fold(Decimal.zero, (a, b) => a + b);

/// API string with fixed [places] (money = 2, quantity = 3).
String toApi(Decimal v, [int places = 2]) => roundHalfUp(v, places).toStringAsFixed(places);

/// Rate for the API and rate fields: 4 decimals with trailing zeros cut down to 2 (the server keeps rates at 4 dp).
/// 100 → "100.00", 33.333333 → "33.3333", 12.345 → "12.345".
String formatRate(Decimal v) {
  var s = roundHalfUp(v, 4).toStringAsFixed(4);
  while (s.endsWith('0') && s.length - s.indexOf('.') > 3) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

/// Indian digit grouping: 12,34,567.89
String groupIndian(String digits) {
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

/// Formats as Indian currency: ₹ 1,23,456.78 (negative: -₹ 1,234.00).
String formatInr(Decimal? value, {bool symbol = true, int places = 2}) {
  final v = roundHalfUp(value ?? Decimal.zero, places);
  final negative = v < Decimal.zero;
  final fixed = (negative ? -v : v).toStringAsFixed(places);
  final dot = fixed.indexOf('.');
  final intPart = dot < 0 ? fixed : fixed.substring(0, dot);
  final frac = dot < 0 ? '' : fixed.substring(dot);
  final body = '${groupIndian(intPart)}$frac';
  return '${negative ? '-' : ''}${symbol ? '₹ ' : ''}$body';
}

/// Quantity display: up to 3 decimals, trailing zeros stripped.
String formatQty(Decimal? value) {
  final v = roundHalfUp(value ?? Decimal.zero, 3);
  var s = v.toStringAsFixed(3);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  return s;
}

/// Percent display: 18, 2.5, 12.75
String formatPct(Decimal? value) => '${formatQty(value)}%';
