import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/core/context/app_context.dart';
import 'package:aristo_billing/features/company/data/company.dart';
import 'package:aristo_billing/features/vouchers/data/voucher.dart';
import 'package:aristo_billing/features/vouchers/data/voucher_repository.dart';
import 'package:aristo_billing/features/vouchers/presentation/books_xml_export_screen.dart';
import 'package:aristo_billing/features/vouchers/presentation/sales_xml_import_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// APP-IMP-04: masters and every kind of entry as XML.
const _checked = <String, dynamic>{
  'id': 9,
  'status': 'validated',
  'total': 4,
  'valid': 2,
  'invalid': 1,
  'existing': 1,
  'left_out': 0,
  'amount': '118000.00',
  'new_ledgers': ['Ravi & Sons'],
  'new_products': <String>[],
  'openings_in_file': 1,
  'kinds': [
    {'kind': 'Ledger', 'total': 2, 'ready': 1, 'existing': 1, 'problems': 0, 'left_out': 0, 'amount': '0.00'},
    {'kind': 'Sales', 'total': 2, 'ready': 1, 'existing': 0, 'problems': 1, 'left_out': 0, 'amount': '118000.00'},
  ],
  'preview': [
    {
      'row': 0,
      'kind': 'Ledger',
      'number': 'Ravi & Sons',
      'date': null,
      'party': 'Sundry Debtors',
      'total': null,
      'status': 'Ready',
      'notes': '',
    },
    {
      'row': 1,
      'kind': 'Sales',
      'number': 'INV/1',
      'date': '01-05-2026',
      'party': 'Ravi & Sons',
      'total': '118000.00',
      'status': 'Ready',
      'notes': '',
    },
    {
      'row': 2,
      'kind': 'Sales',
      'number': 'INV/2',
      'date': '02-05-2026',
      'party': 'Ravi & Sons',
      'total': '118.00',
      'status': 'Has problems',
      'notes': 'Insufficient stock for Chair: available 0.',
    },
  ],
};

void main() {
  BooksXmlRequest request({List<VoucherType> types = const [], bool masters = true, bool openings = false}) => (
    from: DateTime(2026, 4, 1),
    to: DateTime(2027, 3, 31),
    types: types,
    masters: masters,
    openings: openings,
    ownTypes: false,
  );

  test('export query and file name match the server', () {
    final some = request(types: [VoucherType.sales, VoucherType.stockJournal], masters: false, openings: true);
    expect(booksXmlQuery(some), {
      'from': '2026-04-01',
      'to': '2027-03-31',
      'types[]': ['sales', 'stock_journal'],
      'masters': 0,
      'openings': 0,
      'own_types': 0,
    });
    expect(booksXmlFileName('Demo Traders', some), 'Books-XML-Demo-Traders-2026-04-01-to-2027-03-31.xml');
    // No kinds: masters only, so no dates.
    expect(booksXmlQuery(request(openings: true)), {'masters': 1, 'openings': 1, 'own_types': 0});
    expect(booksXmlFileName('Demo Traders', request()), 'Masters-XML-Demo-Traders.xml');
  });

  test('result line matches the web', () {
    expect(
      booksImportResultLine(_checked),
      'Imported 1 entry, 1 new ledger and 0 new items. 1 already in your books. 1 skipped.',
    );
  });

  testWidgets('shows counts per kind with a total and imports what is ready', (t) async {
    t.view.physicalSize = const Size(360 * 3, 3000 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    var pressed = false;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: BooksXmlPreview(import: _checked, onImport: () => pressed = true),
          ),
        ),
      ),
    );
    expect(find.text('1 of 2 · ₹ 1,18,000.00'), findsOneWidget);
    expect(find.text('2 of 4 · ₹ 1,18,000.00'), findsOneWidget);
    expect(find.text('Sales · INV/2'), findsOneWidget);
    expect(find.textContaining('Insufficient stock for Chair'), findsOneWidget);
    await t.tap(find.text('Import what is ready'));
    expect(pressed, isTrue);
  });

  testWidgets('the screens fit a small phone; sales only hides the opening balances; nothing ticked is refused', (
    t,
  ) async {
    t.view.physicalSize = const Size(360 * 3, 2600 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final scope = CompanyScope(
      company: Company.fromJson({'id': 1, 'name': 'Demo Traders'}),
      fy: FinancialYear.fromJson({'id': 1, 'label': '2026-27', 'start_date': '2026-04-01', 'end_date': '2027-03-31'}),
    );
    Future<void> show(Widget home) => t.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [companyScopeProvider.overrideWithValue(scope)],
        child: MaterialApp(theme: AppTheme.build(AppThemeKey.aristo), home: home),
      ),
    );

    await show(const SalesXmlImportScreen());
    expect(find.text('Bring opening balances and opening stock'), findsOneWidget);
    await t.tap(find.text('Sales bills only'));
    await t.pump();
    expect(find.text('Bring opening balances and opening stock'), findsNothing);
    await show(const SalesXmlImportScreen(salesOnly: true));
    expect(find.text('Bring opening balances and opening stock'), findsNothing);

    await show(const BooksXmlExportScreen());
    await t.tap(find.text('All kinds of entries'));
    await t.tap(find.text('All masters'));
    await t.pump();
    await t.tap(find.text('Download XML'));
    await t.pump();
    expect(find.text('Choose what to export.'), findsOneWidget);
  });
}
