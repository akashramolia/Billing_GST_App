import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../data/report_catalog.dart';
import '../data/report_repository.dart';

/// Pure helpers behind the report screen (APP-RPT-05): which column is the row's title,
/// which is its main amount, what goes on the second line, sorting and period presets.
/// Kept free of widgets so they are unit-tested.

/// Totals that count as a row's main amount, in order of preference (same list as the server's summary).
const _mainKeys = ['total', 'invoice_value', 'amount', 'balance', 'pending', 'value', 'closing'];

String formatCell(Object? v, ColType type, [Map<String, dynamic>? row, String? key]) {
  if (v == null || '$v'.isEmpty) return '';
  switch (type) {
    case ColType.money:
      return formatInr(dec(v), symbol: false);
    case ColType.qty:
      return formatQty(dec(v));
    case ColType.pct:
      return formatPct(dec(v));
    case ColType.int:
      return '$v';
    case ColType.date:
      return displayDate(DateTime.tryParse('$v'));
    case ColType.drcr:
      if (v is Map) {
        final m = v.cast<String, dynamic>();
        return '${formatInr(m.dec('amount'), symbol: false)} ${m.str('type', 'dr').toUpperCase() == 'DR' ? 'Dr' : 'Cr'}';
      }
      final d = dec(v);
      final side = row?.strOrNull('${key}_type');
      return '${formatInr(d.abs(), symbol: false)} ${side != null ? (side.toLowerCase() == 'dr' ? 'Dr' : 'Cr') : (d >= Decimal.zero ? 'Dr' : 'Cr')}';
    case ColType.text:
      return v is Map ? (v['name'] ?? '').toString() : '$v';
  }
}

/// True when a numeric cell is empty or zero (shown as "–" or hidden).
bool isNil(Object? v, ColType type) {
  if (v == null || '$v'.isEmpty) return true;
  if (type == ColType.money || type == ColType.qty || type == ColType.int || type == ColType.pct) {
    return dec(v) == Decimal.zero;
  }
  return false;
}

/// How one row is laid out as a card on a phone.
class RowLayout {
  const RowLayout({
    required this.title,
    required this.meta,
    required this.main,
    required this.numbers,
    this.drCr = false,
  });

  /// Debit/credit books (ledger, day book): the right side shows whichever side is non-zero, with Dr/Cr.
  final bool drCr;

  /// Column shown as the card title (first non-date text column, else the first column).
  final ReportColumn title;

  /// Text/date columns shown on the second line, joined with " · ".
  final List<ReportColumn> meta;

  /// Column shown big on the right (the row's main amount), if any.
  final ReportColumn? main;

  /// Other numeric columns shown as "Label value" on the third line (zeros hidden).
  final List<ReportColumn> numbers;

  /// A status column that says something about every row, not only "Cancelled".
  static bool _isResult(ReportColumn c) => c.key == 'status' && c.label == 'Result';

  static RowLayout of(List<ReportColumn> cols) {
    // The Bank Book of all accounts starts with the account's name, which is not what the entry is about.
    // The same for the result ("Matched") that a GSTR-2A / 2B row starts with.
    final title = cols.firstWhere(
      // GSTR-3B: "Outward taxable supplies", not the table number before it.
      (c) =>
          c.type == ColType.text &&
          c.key != 'account' &&
          !_isResult(c) &&
          !(c.key == 'table' && cols.any((x) => x.key == 'name')),
      orElse: () => cols.first,
    );
    final numeric = cols.where((c) => c.numeric).toList();
    ReportColumn? main;
    for (final k in _mainKeys) {
      main = numeric.where((c) => c.key == k && c.type != ColType.qty).firstOrNull;
      if (main != null) break;
    }
    final keys = cols.map((c) => c.key).toSet();
    final drCr = main == null && keys.contains('debit') && keys.contains('credit');
    // GST tables: the taxable value says more than the last tax column.
    if (!drCr) main ??= numeric.where((c) => c.key == 'taxable').firstOrNull;
    if (!drCr) main ??= numeric.where((c) => c.type == ColType.money || c.type == ColType.drcr).lastOrNull;
    final metaCols = cols.where((c) => c != title && !c.numeric && (c.key != 'status' || _isResult(c))).toList();
    // A text "balance" (ledger running balance, "1,200.00 Dr") is the row's figure when nothing numeric is better.
    final textBalance = metaCols.where((c) => c.key == 'balance').firstOrNull;
    if (textBalance != null) metaCols.remove(textBalance);
    return RowLayout(
      title: title,
      meta: metaCols,
      main: main,
      drCr: drCr,
      numbers: [
        for (final c in numeric)
          if (c != main && !(drCr && (c.key == 'debit' || c.key == 'credit'))) c,
        ?textBalance,
      ],
    );
  }
}

/// Right-hand figure of a debit/credit row: "1,200.00 Dr" or "500.00 Cr".
String drCrText(Map<String, dynamic> row) {
  final d = dec(row['debit']);
  final c = dec(row['credit']);
  if (d != Decimal.zero) return '${formatInr(d, symbol: false)} Dr';
  if (c != Decimal.zero) return '${formatInr(c, symbol: false)} Cr';
  return '';
}

/// Right-hand figure of a Bank Book row: "+ 1,200.00" for money in, "− 500.00" for money out.
String bankText(Map<String, dynamic> row) {
  final d = dec(row['debit']);
  final c = dec(row['credit']);
  if (d != Decimal.zero) return '+ ${formatInr(d, symbol: false)}';
  if (c != Decimal.zero) return '− ${formatInr(c, symbol: false)}';
  return '';
}

/// Figures on the right of a grouped (tree) row, at most two.
/// Debit/credit reports (trial balance, group summary) show the row's balance as "1,200.00 Dr";
/// other columns follow, labelled when more than one figure is shown.
List<String> treeFigures(Map<String, dynamic> row, RowLayout layout) {
  final side = layout.drCr ? drCrText(row) : '';
  final numbers = [
    ?layout.main,
    ...layout.numbers,
  ].where((c) => !isNil(row[c.key], c.type)).take(side.isEmpty ? 2 : 1).toList();
  final labelled = numbers.length + (side.isEmpty ? 0 : 1) > 1;
  return [
    if (side.isNotEmpty) side,
    for (final c in numbers)
      labelled
          ? '${c.label} ${formatCell(row[c.key], c.type, row, c.key)}'
          : formatCell(row[c.key], c.type, row, c.key),
  ];
}

/// Status chip text for cancelled rows.
bool isCancelledRow(Map<String, dynamic> row) => (row.strOrNull('status') ?? '').toLowerCase() == 'cancelled';

/// Flat lists can be sorted; grouped reports (TB, P&L, BS) and running-balance books keep the server's order.
bool isSortable(ReportResult r) {
  if (r.columns.any((c) => c.key == 'balance' && c.type != ColType.money)) return false;
  return !r.rows
      .take(50)
      .any(
        (row) =>
            row.containsKey('level') ||
            row.containsKey('kind') ||
            row.containsKey('section') ||
            row.intOf('_depth') > 0,
      );
}

/// Sorts rows by [col]; numbers compare as decimals, text case-insensitively.
List<Map<String, dynamic>> sortRows(List<Map<String, dynamic>> rows, ReportColumn col, {bool descending = true}) {
  final out = [...rows];
  int cmp(Map<String, dynamic> a, Map<String, dynamic> b) {
    if (col.numeric) return dec(a[col.key]).compareTo(dec(b[col.key]));
    return formatCell(a[col.key], col.type).toLowerCase().compareTo(formatCell(b[col.key], col.type).toLowerCase());
  }

  out.sort((a, b) => descending ? cmp(b, a) : cmp(a, b));
  return out;
}

/// Rows whose text columns contain [query].
List<Map<String, dynamic>> searchRows(List<Map<String, dynamic>> rows, List<ReportColumn> cols, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return rows;
  final text = cols.where((c) => !c.numeric).toList();
  return rows.where((r) => text.any((c) => formatCell(r[c.key], c.type, r, c.key).toLowerCase().contains(q))).toList();
}

/// Headline tiles: the server's `meta.summary`, else the main column's total.
List<SummaryTile> summaryOf(ReportResult r) {
  if (r.summary.isNotEmpty) return r.summary;
  final main = r.columns.isEmpty ? null : RowLayout.of(r.columns).main;
  if (main == null || r.totals[main.key] == null) return const [];
  return [SummaryTile(key: main.key, label: main.label, value: '${r.totals[main.key]}', type: 'money')];
}

String tileValue(SummaryTile t) => switch (t.type) {
  'money' => formatInr(dec(t.value)),
  'qty' || 'int' => groupedQty(dec(t.value)),
  _ => t.value,
};

/// Quantity with Indian grouping: 12,34,567.5
String groupedQty(Decimal v) {
  final s = formatQty(v.abs());
  final dot = s.indexOf('.');
  final whole = dot < 0 ? s : s.substring(0, dot);
  return '${v < Decimal.zero ? '-' : ''}${groupIndian(whole)}${dot < 0 ? '' : s.substring(dot)}';
}

/// The months of a GST return picker, newest first: this month back to [count] months ago, as YYYY-MM.
List<String> returnMonths(DateTime now, {int count = 24}) => [
  for (var i = 0; i < count; i++) monthKey(DateTime(now.year, now.month - i)),
];

String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "2026-12" → "December 2026".
String monthLabel(String key) {
  final p = key.split('-');
  return '${_monthNames[int.parse(p[1]) - 1]} ${p[0]}';
}

/// Period presets: (key, label).
const kPeriodPresets = [
  ('today', 'Today'),
  ('yesterday', 'Yesterday'),
  ('week', 'This week'),
  ('month', 'This month'),
  ('last_month', 'Last month'),
  ('quarter', 'This quarter'),
  ('fy', 'This FY'),
];

/// From/to for a preset, relative to [now]; "This FY" uses [fyStart]/[fyEnd].
(DateTime, DateTime) presetRange(String key, DateTime now, DateTime fyStart, DateTime fyEnd) {
  final today = DateTime(now.year, now.month, now.day);
  return switch (key) {
    'today' => (today, today),
    'yesterday' => (today.subtract(const Duration(days: 1)), today.subtract(const Duration(days: 1))),
    'week' => (today.subtract(Duration(days: today.weekday - 1)), today),
    'month' => (DateTime(today.year, today.month, 1), today),
    'last_month' => (DateTime(today.year, today.month - 1, 1), DateTime(today.year, today.month, 0)),
    'quarter' => (DateTime(today.year, ((today.month - 1) ~/ 3) * 3 + 1, 1), today),
    _ => (fyStart, fyEnd.isBefore(today) ? fyEnd : today),
  };
}

/// Preset matching [from]/[to], for the highlighted chip.
String? activePreset(DateTime? from, DateTime? to, DateTime now, DateTime fyStart, DateTime fyEnd) {
  if (from == null || to == null) return null;
  for (final p in kPeriodPresets) {
    final (f, t) = presetRange(p.$1, now, fyStart, fyEnd);
    if (f == from && t == to) return p.$1;
  }
  return null;
}

/// Short period label: "1 Apr – 17 Dec 2026" (year once when both dates share it).
String periodLabel(DateTime from, DateTime to) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  String d(DateTime x, {bool year = true}) => '${x.day} ${m[x.month - 1]}${year ? ' ${x.year}' : ''}';
  if (from == to) return d(from);
  return from.year == to.year ? '${d(from, year: false)} – ${d(to)}' : '${d(from)} – ${d(to)}';
}
