import 'package:aristo_billing/core/widgets/paged_list.dart';
import 'package:aristo_billing/features/masters/presentation/ledger_screens.dart';
import 'package:aristo_billing/features/masters/presentation/statement_view.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Decimal d(String s) => Decimal.parse(s);

void main() {
  test('Outstanding reads the API fields bill_no, bill_date, pending and meta.total_pending', () {
    final o = PartyOutstanding.fromBody({
      'data': [
        {
          'id': 1,
          'voucher_id': 7,
          'bill_no': 'INV/26-27/0001',
          'bill_date': '2026-11-02',
          'due_date': '2026-12-02',
          'amount': '1180.00',
          'pending': '680.00',
          'dr_cr': 'dr',
          'overdue_days': 19,
        },
        {'id': 2, 'voucher_id': 9, 'bill_no': 'INV/26-27/0004', 'bill_date': '2026-12-15', 'pending': '500.00'},
      ],
      'meta': {'total_pending': '1180.00'},
    });
    expect(o.bills.map((b) => b.billNo), ['INV/26-27/0001', 'INV/26-27/0004']);
    expect(o.bills.first.pending, d('680'));
    expect(o.bills.first.date, DateTime(2026, 11, 2));
    expect(o.bills.first.voucherId, 7);
    expect(o.total, d('1180'));
    expect(o.overdueTotal, d('680'));
    expect(o.maxOverdueDays, 19);
  });

  test('Outstanding total falls back to the sum of bills', () {
    final o = PartyOutstanding.fromBody({
      'data': [
        {'bill_no': 'A', 'pending': '10.50'},
        {'bill_no': 'B', 'pending': '4.50'},
      ],
    });
    expect(o.total, d('15'));
  });

  test('Statement reads rows, running balance text and meta.totals', () {
    final st = LedgerStatementData.fromBody({
      'data': [
        {'date': '2026-04-01', 'particulars': 'Opening Balance', 'debit': '1000.00', 'balance': '1,000.00 Dr'},
        {
          'date': '2026-11-02',
          'particulars': 'Sales',
          'voucher_type': 'Sales',
          'voucher_number': 'INV/26-27/0001',
          'voucher_id': 7,
          'debit': '1180.00',
          'credit': null,
          'balance': '2,180.00 Dr',
        },
        {
          'date': '2026-11-10',
          'particulars': 'HDFC Bank',
          'voucher_type': 'Receipt',
          'voucher_number': 'RCT/1',
          'voucher_id': 8,
          'credit': '500.00',
          'balance': '1,680.00 Dr',
        },
      ],
      'meta': {
        'totals': {
          'opening': '1000.00',
          'debit': '1180.00',
          'credit': '500.00',
          'closing': '1680.00',
          'closing_label': '1,680.00 Dr',
        },
      },
    });
    expect(st.lines, hasLength(3));
    expect(st.entries.map((e) => e.number), ['INV/26-27/0001', 'RCT/1']);
    expect(st.entries.last.balance, '1,680.00 Dr');
    expect(st.entries.last.credit, d('500'));
    expect(st.closingLabel, '1,680.00 Dr');
    expect(st.opening, d('1000'));
  });

  test('Totals bar keeps clear of the + button', () {
    // 360 wide screen, extended "+ New sales invoice" button 16 from the right edge.
    const fab = Rect.fromLTWH(160, 600, 184, 56);
    final inset = TotalsBar.fabInset(fab, 360);
    expect(360 - 12 - inset, lessThanOrEqualTo(fab.left - 8));
    expect(TotalsBar.fabInset(null, 360), 0);
    expect(TotalsBar.fabInset(Rect.zero, 360), 0);
  });
}
