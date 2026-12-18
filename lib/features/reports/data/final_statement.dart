import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import '../../../core/network/json.dart';

/// Tally / Miracle P&L and Balance Sheet (APP-RPT-10, web T-140).
/// The server builds the statement (`meta.statement`); the app only lays it out.

/// Options sent with `profit-loss`, `pl-summary` and `balance-sheet`.
class StatementOptions {
  const StatementOptions({
    this.style = 'tally',
    this.detail = 'detailed',
    this.layout = 'horizontal',
    this.scale = 'none',
    this.expand = false,
    this.percent = false,
    this.showZero = false,
    bool? grossProfit,
    this.profitToCapital = true,
  }) : grossProfit = grossProfit ?? style == 'tally';

  /// tally | miracle
  final String style;

  /// detailed | condensed
  final String detail;

  /// horizontal | vertical
  final String layout;

  /// none | thousands | lakhs | crores
  final String scale;
  final bool expand;
  final bool percent;
  final bool showZero;

  /// Trading part with Gross Profit (Tally default on, Miracle default off).
  final bool grossProfit;

  /// Miracle: this year's profit goes into the capital ledgers.
  final bool profitToCapital;

  bool get miracle => style == 'miracle';

  /// A new style starts from that style's own defaults for its switches.
  StatementOptions withStyle(String s) =>
      StatementOptions(style: s, detail: detail, layout: layout, scale: scale, percent: percent, showZero: showZero);

  StatementOptions copyWith({
    String? detail,
    String? layout,
    String? scale,
    bool? expand,
    bool? percent,
    bool? showZero,
    bool? grossProfit,
    bool? profitToCapital,
  }) => StatementOptions(
    style: style,
    detail: detail ?? this.detail,
    layout: layout ?? this.layout,
    scale: scale ?? this.scale,
    expand: expand ?? this.expand,
    percent: percent ?? this.percent,
    showZero: showZero ?? this.showZero,
    grossProfit: grossProfit ?? this.grossProfit,
    profitToCapital: profitToCapital ?? this.profitToCapital,
  );

  Map<String, Object?> toParams() => {
    'style': style,
    'detail': detail,
    'layout': layout,
    'scale': scale,
    'expand': expand ? 1 : 0,
    'percent': percent ? 1 : 0,
    'show_zero': showZero ? 1 : 0,
    'gross_profit': grossProfit ? 1 : 0,
    'profit_to_capital': profitToCapital ? 1 : 0,
  };

  static const scales = {'none': 'Rupees', 'thousands': 'Thousands', 'lakhs': 'Lakhs', 'crores': 'Crores'};
}

class StLine {
  const StLine({required this.name, this.amount, this.percent, this.level = 0, this.ledgerId, this.isGroup = false});
  final String name;
  final String? amount;
  final String? percent;
  final int level;
  final int? ledgerId;
  final bool isGroup;

  static StLine fromJson(Map<String, dynamic> j) => StLine(
    name: j.str('name'),
    amount: j.strOrNull('amount'),
    percent: j.strOrNull('percent'),
    level: j.intOf('level'),
    ledgerId: j.intOrNull('ledger_id'),
    isGroup: j.boolOf('is_group'),
  );
}

class StBlock {
  const StBlock({
    required this.name,
    required this.kind,
    this.amount,
    this.percent,
    this.totalLabel,
    this.lines = const [],
  });
  final String name;

  /// group | stock | carry | result | difference
  final String kind;
  final String? amount;
  final String? percent;
  final String? totalLabel;
  final List<StLine> lines;

  static StBlock fromJson(Map<String, dynamic> j) => StBlock(
    name: j.str('name'),
    kind: j.str('kind', 'group'),
    amount: j.strOrNull('amount'),
    percent: j.strOrNull('percent'),
    totalLabel: j.strOrNull('total_label'),
    lines: [for (final l in j.listOfMaps('lines')) StLine.fromJson(l)],
  );
}

class StSection {
  const StSection({this.title, required this.left, required this.right, this.leftTotal, this.rightTotal});
  final String? title;
  final List<StBlock> left;
  final List<StBlock> right;
  final String? leftTotal;
  final String? rightTotal;

  static StSection fromJson(Map<String, dynamic> j) => StSection(
    title: j.strOrNull('title'),
    left: [for (final b in j.listOfMaps('left')) StBlock.fromJson(b)],
    right: [for (final b in j.listOfMaps('right')) StBlock.fromJson(b)],
    leftTotal: j.strOrNull('left_total'),
    rightTotal: j.strOrNull('right_total'),
  );
}

class FinalStatement {
  const FinalStatement({
    required this.kind,
    required this.format,
    required this.layout,
    required this.leftTitle,
    required this.rightTitle,
    required this.amountLabel,
    this.scaleLabel,
    this.percent = false,
    required this.sections,
  });

  /// pl | bs
  final String kind;

  /// tally | miracle
  final String format;
  final String layout;
  final String leftTitle;
  final String rightTitle;
  final String amountLabel;
  final String? scaleLabel;
  final bool percent;
  final List<StSection> sections;

  bool get miracle => format == 'miracle';

  static FinalStatement? fromJson(Map<String, dynamic>? j) {
    if (j == null || j.listOfMaps('sections').isEmpty) return null;
    final opts = j.mapOrNull('options') ?? const <String, dynamic>{};
    return FinalStatement(
      kind: j.str('kind', 'pl'),
      format: j.str('format', 'tally'),
      layout: opts.str('layout', 'horizontal'),
      leftTitle: j.str('left_title'),
      rightTitle: j.str('right_title'),
      amountLabel: j.str('amount_label'),
      scaleLabel: j.strOrNull('scale_label'),
      percent: opts.boolOf('percent'),
      sections: [for (final s in j.listOfMaps('sections')) StSection.fromJson(s)],
    );
  }
}

/// One printed line of a side. Tally: text | inner | outer. Miracle: inner (amount) | text.
/// style: head | line | sub | total | result | blank
class StRow {
  const StRow(this.text, {this.style = 'line', this.indent = 0, this.inner, this.outer, this.pct, this.ledgerId});
  final String text;
  final String style;
  final int indent;
  final String? inner;
  final String? outer;
  final String? pct;
  final int? ledgerId;
}

/// Same lines as the web/PDF (`StatementLayout::side` on the server).
List<StRow> statementRows(List<StBlock> blocks, {required bool miracle}) {
  final out = <StRow>[];
  for (var i = 0; i < blocks.length; i++) {
    final b = blocks[i];
    final last = i == blocks.length - 1;
    if (miracle) {
      final hasLines = b.lines.isNotEmpty;
      out.add(StRow(b.name, style: 'head', inner: hasLines ? null : b.amount, pct: hasLines ? null : b.percent));
      for (final l in b.lines) {
        out.add(StRow(l.name, indent: l.level, inner: l.amount, pct: l.percent, ledgerId: l.ledgerId));
      }
      if (hasLines) out.add(StRow(b.totalLabel ?? '', style: 'total', inner: b.amount, pct: b.percent));
      if (!last) out.add(const StRow('', style: 'blank'));
      continue;
    }
    final result = b.kind == 'result' || b.kind == 'carry';
    out.add(StRow(b.name, style: result ? 'result' : 'head', outer: b.amount, pct: b.percent));
    for (final l in b.lines) {
      out.add(
        StRow(
          l.name,
          style: l.isGroup ? 'sub' : 'line',
          indent: 1 + l.level,
          inner: l.amount,
          pct: l.percent,
          ledgerId: l.ledgerId,
        ),
      );
    }
    if (b.lines.isNotEmpty && !last) out.add(const StRow('', style: 'blank'));
  }
  return out;
}

/// Indian grouping; a negative prints as (-) like Tally and Miracle; nil is blank.
String stAmount(String? v) {
  if (v == null || v.isEmpty) return '';
  final d = dec(v);
  if (d == Decimal.zero) return '';
  return '${d < Decimal.zero ? '(-)' : ''}${formatInr(d.abs(), symbol: false)}';
}
