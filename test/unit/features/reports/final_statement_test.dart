import 'dart:convert';
import 'dart:io';

import 'package:aristo_billing/features/reports/data/final_statement.dart';
import 'package:flutter_test/flutter_test.dart';

/// APP-RPT-10: Tally / Miracle statement parsing and line layout (same lines as the web/PDF).
void main() {
  final miracle = FinalStatement.fromJson(
    jsonDecode(File('test/fixtures/statement_miracle_pl.json').readAsStringSync()) as Map<String, dynamic>,
  )!;

  test('parses meta.statement', () {
    expect(miracle.miracle, isTrue);
    expect(miracle.percent, isTrue);
    expect(miracle.leftTitle, 'Income Particulars');
    expect(miracle.sections.single.right.last.totalLabel, '(Total Net Profit)');
    expect(miracle.sections.single.right.last.lines.last.ledgerId, 20);
    expect(FinalStatement.fromJson(null), isNull);
    expect(FinalStatement.fromJson({'sections': <Object>[]}), isNull);
  });

  test('Miracle lines: heading, amount before name, total under the amounts', () {
    final rows = statementRows(miracle.sections.single.right, miracle: true);
    expect([for (final r in rows) r.style], ['head', 'line', 'total', 'blank', 'head', 'line', 'line', 'total']);
    expect(rows[1].inner, '3000.00');
    expect(rows[7].text, '(Total Net Profit)');
    expect(rows[7].inner, '7000.00');
  });

  test('Tally lines: block amount outer, ledgers inner and indented', () {
    final blocks = [
      const StBlock(
        name: 'Current Assets',
        kind: 'group',
        amount: '106500.00',
        lines: [
          StLine(name: 'Cash-in-Hand', amount: '106500.00', isGroup: true),
          StLine(name: 'Cash', amount: '106500.00', level: 1, ledgerId: 5),
        ],
      ),
      const StBlock(name: 'Profit & Loss A/c', kind: 'result', amount: '7000.00'),
    ];
    final rows = statementRows(blocks, miracle: false);
    expect([for (final r in rows) r.style], ['head', 'sub', 'line', 'blank', 'result']);
    expect(rows[0].outer, '106500.00');
    expect(rows[2].indent, 2);
    expect(rows[2].inner, '106500.00');
  });

  test('amounts print Indian style with (-) for negatives and blank for nil', () {
    expect(stAmount('-4071.19'), '(-)4,071.19');
    expect(stAmount('4797754.88'), '47,97,754.88');
    expect(stAmount('0.00'), '');
    expect(stAmount(null), '');
  });

  test('options: style defaults and params', () {
    const t = StatementOptions();
    expect(t.grossProfit, isTrue);
    final m = t.withStyle('miracle');
    expect(m.grossProfit, isFalse);
    expect(m.profitToCapital, isTrue);
    expect(m.copyWith(percent: true).toParams(), containsPair('percent', 1));
    expect(m.toParams()['style'], 'miracle');
  });
}
