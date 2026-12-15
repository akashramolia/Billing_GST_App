import 'package:decimal/decimal.dart';

/// Defensive JSON readers. The API sends money/quantities as strings,
/// ids as ints; these helpers tolerate either form.
extension JsonRead on Map<String, dynamic> {
  int? intOrNull(String key) {
    final v = this[key];
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString());
  }

  int intOf(String key, [int fallback = 0]) => intOrNull(key) ?? fallback;

  String? strOrNull(String key) {
    final v = this[key];
    if (v == null) return null;
    final s = v.toString();
    return s.isEmpty ? null : s;
  }

  String str(String key, [String fallback = '']) => strOrNull(key) ?? fallback;

  bool boolOf(String key, [bool fallback = false]) {
    final v = this[key];
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) return v == '1' || v.toLowerCase() == 'true';
    return fallback;
  }

  Decimal dec(String key) => decOrNull(key) ?? Decimal.zero;

  Decimal? decOrNull(String key) {
    final v = this[key];
    if (v == null) return null;
    return Decimal.tryParse(v.toString());
  }

  DateTime? dateOrNull(String key) {
    final v = this[key];
    if (v == null) return null;
    return DateTime.tryParse(v.toString());
  }

  Map<String, dynamic>? mapOrNull(String key) {
    final v = this[key];
    return v is Map ? v.cast<String, dynamic>() : null;
  }

  List<Map<String, dynamic>> listOfMaps(String key) {
    final v = this[key];
    if (v is! List) return const [];
    return v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }
}

/// Unwraps `{data: ...}` envelopes.
Map<String, dynamic> unwrapData(Object? body) {
  if (body is Map) {
    final m = body.cast<String, dynamic>();
    final d = m['data'];
    if (d is Map) return d.cast<String, dynamic>();
    return m;
  }
  return <String, dynamic>{};
}

List<Map<String, dynamic>> unwrapList(Object? body) {
  final raw = body is Map ? body['data'] : body;
  if (raw is! List) return const [];
  return raw.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
}

/// Date to API format `YYYY-MM-DD`.
String apiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
