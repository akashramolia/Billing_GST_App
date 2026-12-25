import 'dart:io';

import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/core/lookups/lookups.dart';
import 'package:aristo_billing/features/masters/data/master_repositories.dart';
import 'package:aristo_billing/features/vouchers/data/purchase_bill.dart';
import 'package:aristo_billing/features/vouchers/data/voucher.dart';
import 'package:aristo_billing/features/vouchers/presentation/purchase_from_pdf_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> _bill() => {
  'client_uuid': '7f1f7c5e-0000-4000-8000-000000000001',
  'supplier': {'name': 'Nova International', 'gstin': '24ABCFS1234K1ZD', 'address': 'Rajkot', 'pincode': '360022'},
  'bill_no': 'NOVA2627195',
  'bill_date': '2026-07-04',
  'date': '2026-07-04',
  'items': [
    {
      'name': 'Chess Game',
      'bill_name': 'F407 - MEMORY CHESS GAME',
      'hsn_sac': '9503',
      'unit_id': 1,
      'charge': false,
      'qty': '30',
      'rate': '88',
      'discount_pct': '0',
      'gst_rate': '5',
    },
    {
      'name': 'GEOMETRIC SHAPE STACKER',
      'bill_name': 'GEOMETRIC SHAPE STACKER',
      'hsn_sac': '950300',
      'unit_id': 1,
      'charge': false,
      'qty': '30',
      'rate': '34',
      'discount_pct': '0',
      'gst_rate': '5',
    },
  ],
  'printed': {'total': '3843.00', 'igst': null, 'cgst': null},
  'buyer_gstins': ['24AAACC1206D1ZM'],
};

/// Answers like the server: a line without GST % is a problem, any other change no longer agrees with the PDF.
class _Repo implements PurchaseBillRepository {
  final sent = <Map<String, dynamic>>[];
  bool saved = false;
  int? existing;

  @override
  Future<BillCheck> check(BillDraft draft) async {
    sent.add(draft.toRequest());
    final same = draft.lines.length == 2 && draft.lines.first.rate == '88';
    return BillCheck({
      'lines': [
        for (final l in draft.lines) {'taxable': '100.00', 'product_id': l.name == 'Chess Game' ? 4 : null},
      ],
      'totals': {
        'qty': '60',
        'taxable': '3660.00',
        'cgst': '91.50',
        'sgst': '91.50',
        'igst': '0.00',
        'round_off': '0.00',
        'total': same ? '3843.00' : '3900.00',
      },
      'matches': same,
      'supplier_id': null,
      'problems': [if (draft.billNo.isEmpty) 'Type the supplier bill no.'],
      'warnings': [if (!same) 'The PDF says ₹ 3,843.00 but these lines come to ₹ 3,900.00.'],
      'voucher_id': existing,
    });
  }

  @override
  Future<BillDraft> read(File pdf) => throw UnimplementedError();

  @override
  Future<Voucher> save(BillDraft draft) async {
    saved = true;
    sent.add(draft.toRequest());
    return Voucher.fromJson({'id': 77, 'voucher_number': 'PUR/26-27/0002', 'date': '2026-07-04'}, VoucherType.purchase);
  }
}

/// APP-PUR-07: purchase bill from the supplier's PDF.
void main() {
  Future<int?> Function() pump(WidgetTester t, _Repo repo, [Map<String, dynamic>? bill]) {
    int? opened;
    return () async {
      if (opened != null) return opened;
      t.view.physicalSize = const Size(360 * 3, 1800 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            purchaseBillRepositoryProvider.overrideWithValue(repo),
            gstRatesProvider.overrideWith((_) async => kDefaultGstRates),
            unitsProvider.overrideWith((_) async => const [Unit(id: 1, code: 'NOS', name: 'Numbers')]),
          ],
          child: MaterialApp(
            theme: AppTheme.build(AppThemeKey.aristo),
            home: Scaffold(
              body: PurchaseBillReview(
                draft: BillDraft(bill ?? _bill()),
                onAnother: () {},
                onSaved: (id) => opened = id,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      return opened;
    };
  }

  testWidgets('shows the bill as read and saves it', (t) async {
    final repo = _Repo();
    final open = pump(t, repo);
    await open();
    expect(find.text('Nova International'), findsOneWidget);
    expect(find.text('New supplier: added when you save'), findsOneWidget);
    expect(find.text('04-07-2026'), findsNWidgets(2));
    expect(find.text('On the bill: F407 - MEMORY CHESS GAME'), findsOneWidget);
    expect(find.text('NEW PRODUCT'), findsOneWidget);
    expect(find.text('Same total as the PDF'), findsOneWidget);
    expect(find.text('₹ 3,843.00'), findsNWidgets(2));

    await t.tap(find.text('Save purchase'));
    await t.pumpAndSettle();
    expect(repo.saved, isTrue);
    expect(repo.sent.last, _bill()); // nothing of the draft is lost on the way back
    expect(await open(), 77);
  });

  testWidgets('a changed line is checked again and a removed one leaves the bill', (t) async {
    final repo = _Repo();
    await pump(t, repo)();
    await t.tap(find.text('Chess Game'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextFormField, '88'), '90.5');
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect((repo.sent.last['items'] as List).first, {...(_bill()['items'] as List).first as Map, 'rate': '90.5'});
    expect(find.textContaining('The PDF says ₹ 3,843.00'), findsOneWidget);
    expect(find.text('Same total as the PDF'), findsNothing);

    await t.tap(find.text('GEOMETRIC SHAPE STACKER'));
    await t.pumpAndSettle();
    await t.tap(find.text('Remove'));
    await t.pumpAndSettle();
    expect(repo.sent.last['items'], hasLength(1));
  });

  testWidgets('a charge goes to a ledger and can be made a product', (t) async {
    final repo = _Repo();
    final bill = _bill();
    (bill['items'] as List).add({
      'name': 'FORWORDING',
      'bill_name': 'FORWORDING',
      'charge': true,
      'ledger': 'Freight & Forwarding Charges',
      'qty': '1',
      'rate': '250',
      'discount_pct': '0',
      'gst_rate': '18',
    });
    await pump(t, repo, bill)();
    expect(find.text('Freight & Forwarding Charges'), findsOneWidget);
    expect(find.text('On the bill: FORWORDING'), findsOneWidget);
    expect(find.text('CHARGE'), findsOneWidget);
    expect(find.text('NEW LEDGER'), findsOneWidget);

    await t.tap(find.text('Freight & Forwarding Charges'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextFormField, 'Freight & Forwarding Charges'), 'Freight Inward');
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    final sent = (repo.sent.last['items'] as List).last as Map;
    expect([sent['charge'], sent['ledger'], sent['rate']], [true, 'Freight Inward', '250']);

    await t.tap(find.text('Freight Inward'));
    await t.pumpAndSettle();
    await t.tap(find.text('Product'));
    await t.pumpAndSettle();
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    final product = (repo.sent.last['items'] as List).last as Map;
    expect([product['charge'], product['ledger'], product['name']], [false, null, 'FORWORDING']);
  });

  test('an edited purchase sends its charges back as ledger lines', () {
    final v = Voucher.fromJson({
      'id': 1,
      'date': '2026-12-25',
      'items': [
        {'product_id': 4, 'product_name': 'Bright bar', 'qty': '154.000', 'rate': '88.0000', 'gst_rate': '18.00'},
        {
          'ledger_id': 9,
          'ledger_name': 'Freight Inward',
          'description': 'FORWORDING',
          'qty': '2.000',
          'rate': '125.0000',
          'taxable_amount': '250.00',
          'gst_rate': '18.00',
          'line_total': '295.00',
        },
      ],
    }, VoucherType.purchase);
    final items = v.toRequest(clientUuid: 'x')['items'] as List;
    expect((items.first as Map)['product_id'], 4);
    expect(items.last, {'ledger_id': 9, 'description': 'FORWORDING', 'amount': '250.00', 'gst_rate': '18.00'});
  });

  testWidgets('a problem stops the save, a bill already entered can be opened', (t) async {
    final repo = _Repo()..existing = 5;
    await pump(t, repo)();
    expect(find.text('Open the saved bill'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextFormField, 'NOVA2627195'), '');
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.text('Type the supplier bill no.'), findsOneWidget);
    expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save purchase')).onPressed, isNull);
    expect(repo.saved, isFalse);
  });
}
