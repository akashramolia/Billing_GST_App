import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/context/app_context.dart';
import '../../../core/files/file_service.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import 'final_statement.dart';
import 'report_catalog.dart';

/// One headline figure from `meta.summary` (the first one is the main figure).
class SummaryTile {
  const SummaryTile({required this.key, required this.label, required this.value, required this.type, this.sub});
  final String key;
  final String label;

  /// Decimal string for money/qty, display text for `text` (e.g. "1,400.00 Cr").
  final String value;

  /// money | qty | int | text
  final String type;
  final String? sub;

  static SummaryTile fromJson(Map<String, dynamic> j) => SummaryTile(
    key: j.str('key'),
    label: j.str('label'),
    value: j.str('value'),
    type: j.str('type', 'money'),
    sub: j.strOrNull('sub'),
  );
}

class ReportResult {
  const ReportResult({
    required this.rows,
    required this.totals,
    required this.columns,
    this.summary = const [],
    this.statement,
    this.notes = const [],
    this.periodLabel,
  });
  final List<Map<String, dynamic>> rows;

  /// Tally / Miracle P&L or Balance Sheet (`meta.statement`), when the report is one.
  final FinalStatement? statement;
  final Map<String, dynamic> totals;
  final List<ReportColumn> columns;
  final List<SummaryTile> summary;

  /// Things to correct or know, from the server (GST returns).
  final List<String> notes;

  /// "December 2026" or "October - December 2026" of a GST return.
  final String? periodLabel;
}

class ReportRepository {
  ReportRepository(this._api, this._scope, this._files);
  final ApiClient _api;
  final CompanyScope _scope;
  final FileService _files;

  Map<String, dynamic> _params(Map<String, Object?> filters) => {
    'fy': _scope.fy.label,
    for (final e in filters.entries)
      if (e.value != null) e.key: e.value,
  };

  Future<ReportResult> run(ReportDef def, Map<String, Object?> filters) async {
    final body = await _api.get(_scope.path('/reports/${def.key}'), query: _params(filters));
    final map = body is Map ? body.cast<String, dynamic>() : <String, dynamic>{'data': body};
    final data = map['data'];
    var rows = data is List
        ? data.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
        : (data is Map ? data.cast<String, dynamic>().listOfMaps('rows') : <Map<String, dynamic>>[]);
    final meta = map.mapOrNull('meta') ?? (data is Map ? data.cast<String, dynamic>() : const <String, dynamic>{});
    final totals = meta.mapOrNull('totals') ?? const <String, dynamic>{};
    final columns = _columns(def, meta, rows);
    rows = _flatten(rows);
    final summary = [for (final t in meta.listOfMaps('summary')) SummaryTile.fromJson(t)];
    return ReportResult(
      rows: rows,
      totals: totals,
      columns: columns,
      summary: summary,
      notes: [for (final n in meta['notes'] is List ? meta['notes'] as List : const []) '$n'],
      periodLabel: meta.strOrNull('period_label'),
      statement: FinalStatement.fromJson(meta.mapOrNull('statement')),
    );
  }

  /// Expands nested `children` (TB/P&L/BS groups) into indented rows.
  List<Map<String, dynamic>> _flatten(List<Map<String, dynamic>> rows, [int depth = 0]) => [
    for (final r in rows) ...[
      {...r, '_depth': r.intOrNull('level') ?? depth},
      ..._flatten(r.listOfMaps('children'), depth + 1),
    ],
  ];

  List<ReportColumn> _columns(ReportDef def, Map<String, dynamic> meta, List<Map<String, dynamic>> rows) {
    final fromApi = meta.listOfMaps('columns');
    if (fromApi.isNotEmpty) {
      return [
        for (final c in fromApi)
          ReportColumn(c.str('key'), c.str('label', c.str('key')), switch (c.str('type')) {
            'money' || 'amount' || 'currency' => ColType.money,
            'qty' || 'quantity' => ColType.qty,
            'date' => ColType.date,
            'percent' || 'pct' => ColType.pct,
            'int' || 'integer' || 'count' => ColType.int,
            'drcr' => ColType.drcr,
            _ => ColType.text,
          }),
      ];
    }
    if (rows.isEmpty) return def.columns;
    final keys = rows.first.keys.toSet();
    final known = def.columns.where((c) => keys.contains(c.key)).toList();
    if (known.length >= 2) return known;
    // Unknown shape: show the row's own scalar fields.
    return [
      for (final k in rows.first.keys)
        if (rows.first[k] is! Map && rows.first[k] is! List && !k.endsWith('_id') && k != 'id')
          ReportColumn(k, _humanise(k), _guessType(rows.first[k])),
    ];
  }

  static String _humanise(String k) {
    final s = k.replaceAll('_', ' ');
    return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
  }

  static ColType _guessType(Object? v) {
    if (v is int) return ColType.int;
    final s = v?.toString() ?? '';
    if (RegExp(r'^-?\d+\.\d{2}$').hasMatch(s)) return ColType.money;
    if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(s)) return ColType.date;
    return ColType.text;
  }

  /// Uploads the GSTR-2A / 2B file downloaded from the GST portal. [month] (YYYY-MM) is used when the file names none.
  Future<Map<String, dynamic>> uploadStatement(String kind, File file, String month) =>
      _api.upload(_scope.path('/gst-statements'), 'file', file, fields: {'kind': kind, 'month': month});

  Future<File> export(ReportDef def, Map<String, Object?> filters, String format) => _files.download(
    _scope.path('/reports/${def.key}'),
    '${def.title}_${_scope.company.name}_${_scope.fy.label}.$format',
    query: {..._params(filters), 'export': format},
  );
}

final reportRepositoryProvider = Provider(
  (ref) =>
      ReportRepository(ref.watch(apiClientProvider), ref.watch(companyScopeProvider), ref.watch(fileServiceProvider)),
);
