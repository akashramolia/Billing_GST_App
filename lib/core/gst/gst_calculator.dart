import 'package:decimal/decimal.dart';

import '../money/money.dart';

/// Preview calculator mirroring docs/GST_AND_ACCOUNTING_RULES.md.
/// The server is authoritative; this only gives instant feedback while typing.
class GstLineInput {
  const GstLineInput({required this.qty, required this.rate, required this.gstRate, this.discountPct});

  final Decimal qty;
  final Decimal rate;
  final Decimal? discountPct;
  final Decimal gstRate;
}

class GstLineResult {
  const GstLineResult({
    required this.gross,
    required this.discount,
    required this.taxable,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.total,
    required this.gstRate,
  });

  final Decimal gross;
  final Decimal discount;
  final Decimal taxable;
  final Decimal cgst;
  final Decimal sgst;
  final Decimal igst;
  final Decimal total;
  final Decimal gstRate;

  Decimal get tax => cgst + sgst + igst;
}

class RateSummary {
  RateSummary(this.rate);
  final Decimal rate;
  Decimal taxable = Decimal.zero;
  Decimal cgst = Decimal.zero;
  Decimal sgst = Decimal.zero;
  Decimal igst = Decimal.zero;
  Decimal get totalTax => cgst + sgst + igst;
  Decimal get value => taxable + totalTax;
}

class GstInvoiceResult {
  const GstInvoiceResult({
    required this.lines,
    required this.totalQty,
    required this.taxable,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.beforeRound,
    required this.roundOff,
    required this.grandTotal,
    required this.isInterState,
    required this.rateSummary,
  });

  final List<GstLineResult> lines;
  final Decimal totalQty;
  final Decimal taxable;
  final Decimal cgst;
  final Decimal sgst;
  final Decimal igst;
  final Decimal beforeRound;
  final Decimal roundOff;
  final Decimal grandTotal;
  final bool isInterState;
  final List<RateSummary> rateSummary;

  Decimal get totalTax => cgst + sgst + igst;
}

class GstCalculator {
  const GstCalculator();

  /// Inter-state when the two state codes differ (both must be known).
  static bool isInterState(String? companyStateCode, String? otherStateCode) {
    if (companyStateCode == null || otherStateCode == null) return false;
    if (companyStateCode.isEmpty || otherStateCode.isEmpty) return false;
    return companyStateCode.padLeft(2, '0') != otherStateCode.padLeft(2, '0');
  }

  GstLineResult line(GstLineInput input, {required bool interState}) {
    final disc = input.discountPct ?? Decimal.zero;
    final gross = input.qty * input.rate;
    final discount = round2(divide(gross * disc, d100));
    final taxable = round2(gross - discount);
    Decimal cgst = Decimal.zero, sgst = Decimal.zero, igst = Decimal.zero;
    if (interState) {
      igst = round2(divide(taxable * input.gstRate, d100));
    } else {
      final half = divide(input.gstRate, d2);
      cgst = round2(divide(taxable * half, d100));
      sgst = cgst;
    }
    return GstLineResult(
      gross: gross,
      discount: discount,
      taxable: taxable,
      cgst: cgst,
      sgst: sgst,
      igst: igst,
      total: taxable + cgst + sgst + igst,
      gstRate: input.gstRate,
    );
  }

  /// Rate (4 dp) that makes a line's taxable amount (after discount, before GST) equal [taxable], so a typed amount
  /// such as a rounded figure sets the rate (web T-214). Works back `rate = taxable × 100 / (qty × (100 − disc%))`, then
  /// picks the 4 dp rate near it whose [line] gives exactly [taxable], or the closest one when no 4 dp rate can (very
  /// large quantities). Null when qty or (100 − disc%) is zero, or the amount is negative.
  Decimal? rateForTaxable({required Decimal qty, required Decimal taxable, Decimal? discountPct, Decimal? gstRate}) {
    final disc = discountPct ?? Decimal.zero;
    final net = d100 - disc;
    final target = round2(taxable);
    if (qty <= Decimal.zero || net <= Decimal.zero || target < Decimal.zero) return null;
    final start = roundHalfUp(divide(target * d100, qty * net), 4);
    final step = Decimal.parse('0.0001');
    Decimal? best;
    Decimal? bestGap;
    for (final k in const [0, -1, 1, -2, 2, -3, 3, -4, 4, -5, 5]) {
      final candidate = start + step * Decimal.fromInt(k);
      if (candidate < Decimal.zero) continue;
      final got = line(
        GstLineInput(qty: qty, rate: candidate, discountPct: disc, gstRate: gstRate ?? Decimal.zero),
        interState: false,
      ).taxable;
      final gap = (got - target).abs();
      if (gap == Decimal.zero) return candidate;
      if (bestGap == null || gap < bestGap) {
        best = candidate;
        bestGap = gap;
      }
    }
    return best;
  }

  GstInvoiceResult invoice(List<GstLineInput> inputs, {required bool interState, bool roundOff = true}) {
    final lines = [for (final i in inputs) line(i, interState: interState)];
    final taxable = sum(lines.map((l) => l.taxable));
    final cgst = sum(lines.map((l) => l.cgst));
    final sgst = sum(lines.map((l) => l.sgst));
    final igst = sum(lines.map((l) => l.igst));
    final before = taxable + cgst + sgst + igst;
    final grand = roundOff ? roundHalfUp(before, 0) : before;
    final summary = <String, RateSummary>{};
    for (final l in lines) {
      final key = formatQty(l.gstRate);
      final s = summary.putIfAbsent(key, () => RateSummary(l.gstRate));
      s.taxable += l.taxable;
      s.cgst += l.cgst;
      s.sgst += l.sgst;
      s.igst += l.igst;
    }
    final sorted = summary.values.toList()..sort((a, b) => a.rate.compareTo(b.rate));
    return GstInvoiceResult(
      lines: lines,
      totalQty: sum(inputs.map((i) => i.qty)),
      taxable: taxable,
      cgst: cgst,
      sgst: sgst,
      igst: igst,
      beforeRound: before,
      roundOff: grand - before,
      grandTotal: grand,
      isInterState: interState,
      rateSummary: sorted,
    );
  }
}
