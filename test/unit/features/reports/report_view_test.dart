import 'package:decimal/decimal.dart';
import 'package:aristo_billing/features/reports/data/report_catalog.dart';
import 'package:aristo_billing/features/reports/data/report_repository.dart';
import 'package:aristo_billing/features/reports/presentation/report_view.dart';
import 'package:flutter_test/flutter_test.dart';

const _customerCols = [
  ReportColumn('name', 'Customer'),
  ReportColumn('qty_sold', 'Qty Sold', ColType.qty),
  ReportColumn('qty', 'Net Qty', ColType.qty),
  ReportColumn('taxable', 'Taxable', ColType.money),
  ReportColumn('cgst', 'CGST', ColType.money),
  ReportColumn('igst', 'IGST', ColType.money),
  ReportColumn('total', 'Total', ColType.money),
];

void main() {
  group('RowLayout', () {
    test('customer-wise: name is the title, total is the main amount', () {
      final l = RowLayout.of(_customerCols);
      expect(l.title.key, 'name');
      expect(l.main?.key, 'total');
      expect(l.numbers.map((c) => c.key), ['qty_sold', 'qty', 'taxable', 'cgst', 'igst']);
    });

    test('ledger: running balance text goes with the figures, not the details', () {
      final l = RowLayout.of(const [
        ReportColumn('date', 'Date', ColType.date),
        ReportColumn('particulars', 'Particulars'),
        ReportColumn('voucher_number', 'Vch No'),
        ReportColumn('debit', 'Debit', ColType.money),
        ReportColumn('credit', 'Credit', ColType.money),
        ReportColumn('balance', 'Balance'),
      ]);
      expect(l.title.key, 'particulars');
      expect(l.meta.map((c) => c.key), ['date', 'voucher_number']);
      expect(l.main, isNull);
      expect(l.drCr, isTrue);
      expect(l.numbers.map((c) => c.key), ['balance']);
      expect(drCrText({'debit': '1200.00', 'credit': null}), '1,200.00 Dr');
      expect(drCrText({'debit': null, 'credit': '500'}), '500.00 Cr');
    });
  });

  test('quantity tiles use Indian grouping', () {
    expect(groupedQty(Decimal.parse('1234567.5')), '12,34,567.5');
    expect(groupedQty(Decimal.parse('-1024')), '-1,024');
  });

  test('isNil treats zero and empty numbers as nil, not text', () {
    expect(isNil('0.00', ColType.money), isTrue);
    expect(isNil(null, ColType.qty), isTrue);
    expect(isNil('12.50', ColType.money), isFalse);
    expect(isNil('0', ColType.text), isFalse);
  });

  test('sortRows sorts decimals numerically and text case-insensitively', () {
    final rows = [
      {'name': 'b', 'total': '900.00'},
      {'name': 'A', 'total': '10000.00'},
      {'name': 'c', 'total': '75.50'},
    ];
    expect(sortRows(rows, _customerCols.last).map((r) => r['name']), ['A', 'b', 'c']);
    expect(sortRows(rows, _customerCols.first, descending: false).map((r) => r['name']), ['A', 'b', 'c']);
    expect(sortRows(rows, _customerCols.last, descending: false).map((r) => r['total']), [
      '75.50',
      '900.00',
      '10000.00',
    ]);
  });

  test('searchRows matches text columns only', () {
    final rows = [
      {'name': 'Abc Ltd', 'total': '7826.94'},
      {'name': 'GREESHA ENGINEERING', 'total': '3581.30'},
    ];
    expect(searchRows(rows, _customerCols, 'greesha').length, 1);
    expect(searchRows(rows, _customerCols, '7826').length, 0);
    expect(searchRows(rows, _customerCols, ' ').length, 2);
  });

  test('grouped reports are not sortable', () {
    final flat = const ReportResult(
      rows: [
        {'name': 'x'},
      ],
      totals: {},
      columns: _customerCols,
    );
    final tree = const ReportResult(
      rows: [
        {'name': 'x', 'level': 0},
      ],
      totals: {},
      columns: _customerCols,
    );
    expect(isSortable(flat), isTrue);
    expect(isSortable(tree), isFalse);
  });

  test('summary falls back to the main column total', () {
    final r = const ReportResult(rows: [], totals: {'total': '11408.24'}, columns: _customerCols);
    final tiles = summaryOf(r);
    expect(tiles.single.key, 'total');
    expect(tileValue(tiles.single), '₹ 11,408.24');
  });

  group('period presets', () {
    final now = DateTime(2026, 12, 17, 15, 30);
    final fyStart = DateTime(2026, 4, 1);
    final fyEnd = DateTime(2027, 3, 31);

    test('ranges', () {
      expect(presetRange('today', now, fyStart, fyEnd), (DateTime(2026, 12, 17), DateTime(2026, 12, 17)));
      expect(presetRange('last_month', now, fyStart, fyEnd), (DateTime(2026, 11, 1), DateTime(2026, 11, 30)));
      expect(presetRange('quarter', now, fyStart, fyEnd), (DateTime(2026, 10, 1), DateTime(2026, 12, 17)));
      expect(presetRange('week', now, fyStart, fyEnd), (DateTime(2026, 12, 14), DateTime(2026, 12, 17)));
      expect(presetRange('fy', now, fyStart, fyEnd), (fyStart, DateTime(2026, 12, 17)));
    });

    test('active preset and label', () {
      expect(activePreset(fyStart, DateTime(2026, 12, 17), now, fyStart, fyEnd), 'fy');
      expect(activePreset(DateTime(2026, 5, 3), DateTime(2026, 6, 1), now, fyStart, fyEnd), isNull);
      expect(periodLabel(fyStart, DateTime(2026, 12, 17)), '1 Apr – 17 Dec 2026');
      expect(periodLabel(DateTime(2026, 12, 1), DateTime(2027, 1, 2)), '1 Dec 2026 – 2 Jan 2027');
    });
  });

  group('treeFigures', () {
    // Columns the server sends for Group summary and Trial balance.
    const tbCols = [
      ReportColumn('name', 'Particulars'),
      ReportColumn('debit', 'Debit', ColType.money),
      ReportColumn('credit', 'Credit', ColType.money),
    ];

    test('group summary rows show their Dr/Cr balance', () {
      final l = RowLayout.of(tbCols);
      expect(l.drCr, isTrue);
      final group = {'name': 'Sundry Debtors', 'level': 0, 'kind': 'group', 'debit': '15000.00', 'credit': null};
      final ledger = {'name': 'Ravi Traders', 'level': 1, 'kind': 'ledger', 'debit': null, 'credit': '2500.50'};
      expect(treeFigures(group, l), ['15,000.00 Dr']);
      expect(treeFigures(ledger, l), ['2,500.50 Cr']);
    });

    test('zero rows show no figure', () {
      expect(treeFigures({'name': 'Cash', 'debit': null, 'credit': null}, RowLayout.of(tbCols)), isEmpty);
    });

    test('other grouped reports keep their main amount', () {
      final l = RowLayout.of(const [
        ReportColumn('name', 'Particulars'),
        ReportColumn('amount', 'Amount', ColType.money),
      ]);
      expect(treeFigures({'name': 'Sales', 'amount': '1200'}, l), ['1,200.00']);
    });
  });
}
