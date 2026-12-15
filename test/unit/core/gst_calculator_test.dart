import 'dart:convert';
import 'dart:io';

import 'package:aristo_billing/core/gst/gst_calculator.dart';
import 'package:aristo_billing/core/money/money.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final vectors = jsonDecode(File('test/fixtures/gst_vectors.json').readAsStringSync()) as Map<String, dynamic>;
  const calc = GstCalculator();

  group('GST vectors', () {
    for (final c in (vectors['cases'] as List).cast<Map<String, dynamic>>()) {
      test(c['name'], () {
        final lines = (c['lines'] as List).cast<Map<String, dynamic>>().map(
          (l) => GstLineInput(
            qty: Decimal.parse(l['qty']),
            rate: Decimal.parse(l['rate']),
            discountPct: Decimal.parse(l['disc']),
            gstRate: Decimal.parse(l['gst']),
          ),
        );
        final r = calc.invoice(lines.toList(), interState: c['inter'] as bool);
        final e = (c['expect'] as Map).cast<String, String>();
        expect(toApi(r.taxable), e['taxable']);
        expect(toApi(r.cgst), e['cgst']);
        expect(toApi(r.sgst), e['sgst']);
        expect(toApi(r.igst), e['igst']);
        expect(toApi(r.roundOff), e['round_off']);
        expect(toApi(r.grandTotal), e['grand']);
      });
    }
  });

  test('inter-state decided by state codes', () {
    expect(GstCalculator.isInterState('24', '24'), isFalse);
    expect(GstCalculator.isInterState('24', '27'), isTrue);
    expect(GstCalculator.isInterState('7', '07'), isFalse);
    expect(GstCalculator.isInterState(null, '27'), isFalse);
  });

  test('rate-wise summary groups by rate', () {
    final r = calc.invoice([
      GstLineInput(qty: Decimal.one, rate: Decimal.fromInt(100), gstRate: Decimal.fromInt(18)),
      GstLineInput(qty: Decimal.one, rate: Decimal.fromInt(50), gstRate: Decimal.fromInt(18)),
      GstLineInput(qty: Decimal.one, rate: Decimal.fromInt(10), gstRate: Decimal.fromInt(5)),
    ], interState: false);
    expect(r.rateSummary.length, 2);
    expect(toApi(r.rateSummary.last.taxable), '150.00');
    expect(toApi(r.rateSummary.last.totalTax), '27.00');
  });

  test('round off can be disabled', () {
    final r = calc.invoice(
      [GstLineInput(qty: Decimal.one, rate: Decimal.parse('10.40'), gstRate: Decimal.zero)],
      interState: false,
      roundOff: false,
    );
    expect(toApi(r.grandTotal), '10.40');
    expect(toApi(r.roundOff), '0.00');
  });
}
