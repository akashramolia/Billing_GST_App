import 'package:aristo_billing/features/vouchers/data/voucher_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Tally sales export query matches GET /exports/tally-sales', () {
    expect(tallySalesQuery(from: DateTime(2026, 4, 1), to: DateTime(2027, 3, 31), voucherType: ' Sales Online '), {
      'from': '2026-04-01',
      'to': '2027-03-31',
      'voucher_type': 'Sales Online',
    });
    // Empty voucher type is left out so the server uses its default "Sales".
    expect(tallySalesQuery(from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 16), voucherType: '  '), {
      'from': '2026-12-01',
      'to': '2026-12-16',
    });
  });

  test('file name is the one the server sends', () {
    expect(
      tallySalesFileName('Shree Ganesh Traders (GJ)', DateTime(2026, 4, 1), DateTime(2027, 3, 31)),
      'Tally-Sales-Shree-Ganesh-Traders-GJ-2026-04-01-to-2027-03-31.xml',
    );
    expect(
      tallySalesFileName('***', DateTime(2026, 4, 1), DateTime(2026, 4, 30)),
      'Tally-Sales-Company-2026-04-01-to-2026-04-30.xml',
    );
  });
}
