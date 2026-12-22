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

  group('rate from a typed amount (rounding a line)', () {
    Decimal? rateFor(String qty, String amount, {String disc = '0', String gst = '18'}) => calc.rateForTaxable(
      qty: Decimal.parse(qty),
      taxable: Decimal.parse(amount),
      discountPct: Decimal.parse(disc),
      gstRate: Decimal.parse(gst),
    );
    String taxableFor(String qty, Decimal rate, {String disc = '0'}) => toApi(
      calc
          .line(
            GstLineInput(qty: Decimal.parse(qty), rate: rate, discountPct: Decimal.parse(disc), gstRate: Decimal.zero),
            interState: false,
          )
          .taxable,
    );

    for (final c in [
      ('2', '500.00', '0', '250.00'),
      ('3', '100.00', '0', '33.3333'),
      ('10', '900.00', '10', '100.00'),
      ('7', '1000.00', '2.5', '146.5201'),
      ('1.25', '99.00', '0', '79.20'),
    ]) {
      test('qty ${c.$1}, disc ${c.$3}% → amount ${c.$2}', () {
        final rate = rateFor(c.$1, c.$2, disc: c.$3)!;
        expect(formatRate(rate), c.$4);
        expect(taxableFor(c.$1, rate, disc: c.$3), c.$2);
      });
    }

    test('large qty picks the nearest 4 dp rate', () {
      final rate = rateFor('1000', '12345.67')!;
      expect(formatRate(rate), '12.3457');
      expect(taxableFor('1000', rate), '12345.70');
    });

    test('no rate for zero qty, 100% discount or a negative amount', () {
      expect(rateFor('0', '100'), isNull);
      expect(rateFor('5', '100', disc: '100'), isNull);
      expect(rateFor('5', '-1'), isNull);
    });
  });

  test('rates go to the API with 2 to 4 decimals', () {
    expect(formatRate(Decimal.fromInt(100)), '100.00');
    expect(formatRate(Decimal.parse('33.333333')), '33.3333');
    expect(formatRate(Decimal.parse('12.345')), '12.345');
    expect(formatRate(Decimal.parse('0.5')), '0.50');
  });
}
