import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import '../network/json.dart';

class IndianState {
  const IndianState({required this.id, required this.name, required this.code});
  final int id;
  final String name;

  /// 2-digit GST state code, e.g. "24".
  final String code;

  factory IndianState.fromJson(Map<String, dynamic> j) => IndianState(
    id: j.intOf('id'),
    name: j.str('name'),
    code: j.str('code', j.str('gst_code', j.str('state_code'))).padLeft(2, '0'),
  );

  @override
  String toString() => '$name ($code)';
}

class Unit {
  const Unit({required this.id, required this.code, required this.name});
  final int id;
  final String code;
  final String name;
  factory Unit.fromJson(Map<String, dynamic> j) =>
      Unit(id: j.intOf('id'), code: j.str('code', j.str('symbol')), name: j.str('name', j.str('code')));
}

class InvoiceTemplate {
  const InvoiceTemplate({required this.key, required this.name, this.previewUrl});
  final String key;
  final String name;
  final String? previewUrl;
  factory InvoiceTemplate.fromJson(Map<String, dynamic> j) => InvoiceTemplate(
    key: j.str('key', j.str('code', j.str('id'))),
    name: j.str('name', j.str('key')),
    previewUrl: j.strOrNull('preview_url'),
  );
}

/// Fallback designs agreed for launch.
const kDefaultInvoiceTemplates = [
  InvoiceTemplate(key: 'classic', name: 'Classic'),
  InvoiceTemplate(key: 'modern', name: 'Modern'),
  InvoiceTemplate(key: 'compact', name: 'Compact'),
];

/// Fallback GST slabs; the server list wins when available.
final kDefaultGstRates = [0, 5, 12, 18, 28].map(Decimal.fromInt).toList();

/// Session-cached global lookups (MasterDataCache).
final statesProvider = FutureProvider<List<IndianState>>((ref) async {
  final list = await ref.watch(apiClientProvider).getList('/states');
  return list.map(IndianState.fromJson).toList()..sort((a, b) => a.name.compareTo(b.name));
});

final gstRatesProvider = FutureProvider<List<Decimal>>((ref) async {
  try {
    final raw = await ref.watch(apiClientProvider).get('/gst-rates');
    final list = raw is Map ? raw['data'] : raw;
    if (list is List && list.isNotEmpty) {
      return list
          .map((e) => Decimal.tryParse((e is Map ? (e['rate'] ?? e['value']) : e).toString()))
          .whereType<Decimal>()
          .toList()
        ..sort();
    }
  } catch (_) {}
  return kDefaultGstRates;
});

final invoiceTemplatesProvider = FutureProvider<List<InvoiceTemplate>>((ref) async {
  try {
    final list = await ref.watch(apiClientProvider).getList('/invoice-templates');
    if (list.isNotEmpty) return list.map(InvoiceTemplate.fromJson).toList();
  } catch (_) {}
  return kDefaultInvoiceTemplates;
});

IndianState? stateById(List<IndianState> states, int? id) {
  if (id == null) return null;
  for (final s in states) {
    if (s.id == id) return s;
  }
  return null;
}

IndianState? stateByCode(List<IndianState> states, String? code) {
  if (code == null) return null;
  for (final s in states) {
    if (s.code == code.padLeft(2, '0')) return s;
  }
  return null;
}
