import 'package:aristo_billing/core/network/paged.dart';
import 'package:aristo_billing/features/vouchers/data/voucher.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sales invoice request matches the web API contract', () {
    final v = Voucher(
      type: VoucherType.sales,
      date: DateTime(2026, 12, 20),
      partyLedgerId: 45,
      placeOfSupplyStateId: 24,
      accountLedgerId: 7,
      creditDays: 30,
      template: 'classic',
      items: [
        VoucherItem(productId: 12, qty: Decimal.parse('10'), rate: Decimal.parse('100'), gstRate: Decimal.parse('18')),
      ],
    );
    final body = v.toRequest(clientUuid: 'u-1');
    expect(body['client_uuid'], 'u-1');
    expect(body['date'], '2026-12-20');
    expect(body['party_ledger_id'], 45);
    expect(body['place_of_supply_state_id'], 24);
    expect(body['main_ledger_id'], 7);
    expect(body['credit_days'], 30);
    expect(body['template'], 'classic');
    final item = (body['items'] as List).single as Map;
    expect(item['product_id'], 12);
    expect(item['qty'], '10.000');
    expect(item['rate'], '100.00');
    expect(item['discount_pct'], '0.00');
    expect(item['gst_rate'], '18.00');
  });

  test('receipt request carries allocations', () {
    final v = Voucher(
      type: VoucherType.receipt,
      date: DateTime(2026, 12, 21),
      cashBankLedgerId: 3,
      paymentMode: 'upi',
      referenceNo: 'UTR1',
      lines: [
        LedgerLine(
          ledgerId: 45,
          amount: Decimal.parse('1500'),
          allocations: [
            BillAllocation(type: 'against', billReferenceId: 9, amount: Decimal.parse('1180')),
            BillAllocation(type: 'advance', amount: Decimal.parse('320')),
          ],
        ),
      ],
    );
    final body = v.toRequest(clientUuid: 'u-2');
    expect(body['cash_bank_ledger_id'], 3);
    expect(body['payment_mode'], 'upi');
    final line = (body['items'] as List).single as Map;
    expect(line['amount'], '1500.00');
    expect((line['allocations'] as List).length, 2);
    expect((line['allocations'] as List).first, {'type': 'against', 'bill_reference_id': 9, 'amount': '1180.00'});
  });

  test('journal request sends dr_cr items', () {
    final v = Voucher(
      type: VoucherType.journal,
      date: DateTime(2026, 12, 21),
      lines: [
        LedgerLine(isDebit: true, ledgerId: 1, amount: Decimal.parse('500')),
        LedgerLine(isDebit: false, ledgerId: 2, amount: Decimal.parse('500')),
      ],
    );
    final lines = v.toRequest(clientUuid: 'u')['items'] as List;
    expect(lines.first, {'dr_cr': 'dr', 'ledger_id': 1, 'amount': '500.00'});
    expect(lines.last, {'dr_cr': 'cr', 'ledger_id': 2, 'amount': '500.00'});
  });

  test('voucher parses server response', () {
    final v = Voucher.fromJson({
      'id': 5,
      'type': 'sales_invoice',
      'voucher_number': 'INV/26-27/0001',
      'date': '2026-12-20',
      'status': 'cancelled',
      'party': {'id': 45, 'name': 'ABC Traders', 'gstin': '24AAAAA0000A1Z5'},
      'items': [
        {
          'product_id': 12,
          'product_name': 'Pen',
          'qty': '10.000',
          'rate': '100.00',
          'gst_rate': '18.00',
          'total': '1180.00',
        },
      ],
      'taxable_total': '1000.00',
      'cgst_total': '90.00',
      'sgst_total': '90.00',
      'igst_total': '0.00',
      'round_off': '0.00',
      'grand_total': '1180.00',
      'is_interstate': false,
    }, VoucherType.purchase);
    expect(v.type, VoucherType.sales);
    expect(v.number, 'INV/26-27/0001');
    expect(v.isCancelled, isTrue);
    expect(v.partyName, 'ABC Traders');
    expect(v.items.single.qty, Decimal.parse('10'));
    expect(v.amount, Decimal.parse('1180'));
    expect(v.isInterState, isFalse);
  });

  test('purchase sends supplier bill as reference_no/reference_date', () {
    final v = Voucher(
      type: VoucherType.purchase,
      date: DateTime(2026, 12, 20),
      billNo: 'SB-77',
      billDate: DateTime(2026, 12, 18),
    );
    final body = v.toRequest(clientUuid: 'u');
    expect(body['reference_no'], 'SB-77');
    expect(body['reference_date'], '2026-12-18');
  });

  test('receipt response items become ledger lines', () {
    final v = Voucher.fromJson({
      'id': 9,
      'voucher_type': 'receipt',
      'voucher_number': 'RCT/1',
      'date': '2026-12-21',
      'items': [
        {
          'ledger_id': 45,
          'amount': '1500.00',
          'allocations': [
            {'type': 'against', 'bill_reference_id': 3, 'amount': '1500.00'},
          ],
        },
      ],
    }, VoucherType.receipt);
    expect(v.items, isEmpty);
    expect(v.lines.single.ledgerId, 45);
    expect(v.lines.single.allocations.single.billReferenceId, 3);
  });

  test('paged list parses Laravel meta', () {
    final p = Paged.fromJson({
      'data': [
        {'id': 1},
        {'id': 2},
      ],
      'meta': {'current_page': 1, 'last_page': 3, 'total': 52, 'per_page': 25},
    }, (j) => j['id'] as int);
    expect(p.items, [1, 2]);
    expect(p.hasMore, isTrue);
    expect(p.total, 52);
  });
}
