import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/core/context/app_context.dart';
import 'package:aristo_billing/core/lookups/lookups.dart';
import 'package:aristo_billing/core/network/paged.dart';
import 'package:aristo_billing/features/company/data/company.dart';
import 'package:aristo_billing/features/gst_portal/data/gst_portal.dart';
import 'package:aristo_billing/features/gst_portal/presentation/portal_bills_screen.dart';
import 'package:aristo_billing/features/masters/data/master_repositories.dart';
import 'package:aristo_billing/features/masters/data/models.dart';
import 'package:aristo_billing/features/reports/data/report_catalog.dart';
import 'package:aristo_billing/features/reports/presentation/report_view.dart';
import 'package:aristo_billing/features/settings/data/company_settings.dart';
import 'package:aristo_billing/features/settings/presentation/backup_screen.dart';
import 'package:aristo_billing/features/vouchers/data/voucher.dart';
import 'package:aristo_billing/features/vouchers/data/voucher_repository.dart';
import 'package:aristo_billing/features/vouchers/presentation/stock_voucher_form.dart';
import 'package:aristo_billing/features/vouchers/presentation/voucher_detail_screen.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Settings extends CompanySettingsController {
  @override
  Future<CompanySettings> build() async => const CompanySettings({});
}

class _Ctx extends AppContextController {
  @override
  Future<AppContextState> build() async => const AppContextState();
}

class _Portal implements GstPortalRepository {
  @override
  Future<Paged<PortalBill>> pending(GstPortal p, ListQuery q, {bool all = false}) async => Paged.fromJson({
    'data': [
      {
        'voucher_id': 1,
        'voucher_type': 'sales',
        'voucher_number': 'INV/1',
        'party_name': 'Ready Co',
        'grand_total': '96760.00',
        'problems': <String>[],
        'eway_bill': {'id': 5, 'transport_mode': 1, 'vehicle_no': 'GJ05AB1234', 'distance_km': 150},
      },
      {
        'voucher_id': 2,
        'voucher_type': 'sales',
        'voucher_number': 'INV/2',
        'party_name': 'Missing Co',
        'grand_total': '60000.00',
        'problems': ['PIN code of Missing Co is missing'],
        'eway_bill': null,
      },
    ],
    'meta': {'total': 2},
  }, (j) => PortalBill.fromJson(j, p, pending: true));

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final _scope = CompanyScope(
  company: Company.fromJson({'id': 1, 'name': 'Test Co'}),
  fy: FinancialYear.fromJson({'id': 1, 'label': '2026-27', 'start_date': '2026-04-01', 'end_date': '2027-03-31'}),
);

Decimal d(String s) => Decimal.parse(s);

Map<String, dynamic> _challan(int id, {Map<String, dynamic>? billedIn}) => {
  'id': id,
  'voucher_type': 'delivery_challan',
  'voucher_number': 'DC/$id',
  'date': '2026-12-20',
  'party_ledger_id': 9,
  'party_name': 'Ravi',
  'salesman_id': 3,
  'salesman': {'id': 3, 'name': 'Asha'},
  'grand_total': '118.00',
  'billed_in': billedIn,
  'items': [
    {'product_id': 4, 'product_name': 'Cable', 'qty': '1.000', 'rate': '100.0000', 'gst_rate': '18.00'},
  ],
};

/// APP-NDC, APP-EWB, APP-GSR and APP-SET-08 (web T-239..T-246).
void main() {
  Future<void> show(WidgetTester t, Widget home, {List<dynamic> overrides = const []}) async {
    t.view.physicalSize = const Size(390 * 3, 1600 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          companyScopeProvider.overrideWithValue(_scope),
          companySettingsProvider.overrideWith(_Settings.new),
          ...overrides,
        ],
        child: MaterialApp(theme: AppTheme.build(AppThemeKey.aristo), home: home),
      ),
    );
    await t.pumpAndSettle();
  }

  test('a purchase challan is not read as a purchase', () {
    expect(Voucher.fromJson({'voucher_type': 'purchase_challan'}, VoucherType.sales).type, VoucherType.purchaseChallan);
  });

  test('a bill made from two challans carries their lines, salesman and ids; an edit does not', () {
    final from = [
      for (final i in [1, 2]) Voucher.fromJson(_challan(i), VoucherType.deliveryChallan),
    ];
    final links = [for (final v in from) VoucherLink(id: v.id!, type: v.type, number: v.number!)];
    final bill = VoucherRepository.copyOf(from, VoucherType.sales, sources: links);
    final body = bill.toRequest(clientUuid: 'u');
    expect(body['source_voucher_ids'], [1, 2]);
    expect(body['salesman_id'], 3);
    expect(body['items'], hasLength(2));

    final saved = Voucher.fromJson({
      ..._challan(8),
      'voucher_type': 'sales',
      'sources': [
        {'id': 1, 'voucher_type': 'delivery_challan', 'voucher_number': 'DC/1'},
      ],
    }, VoucherType.sales);
    expect(saved.sources.single.number, 'DC/1');
    expect(saved.toRequest(clientUuid: 'u').containsKey('source_voucher_ids'), isFalse);
  });

  test('an expense line reads the amount before GST and sends no sales fields', () {
    final v = Voucher.fromJson({
      'voucher_type': 'gst_expense',
      'cash_bank_ledger_id': 2,
      'itc_eligible': false,
      'items': [
        {
          'ledger_id': 7,
          'ledger_name': 'Rent',
          'rate': '0',
          'taxable_amount': '1000.00',
          'gst_rate': '18',
          'amount': '1180',
        },
      ],
    }, VoucherType.gstExpense);
    expect(v.items.single.rate, d('1000'));
    final body = v.toRequest(clientUuid: 'u');
    expect((body['items'] as List).single, containsPair('amount', '1000.00'));
    expect(body['itc_eligible'], false);
    expect(body['cash_bank_ledger_id'], 2);
    expect(body.containsKey('main_ledger_id'), isFalse);
    expect(body.containsKey('salesman_id'), isFalse);
  });

  test('stock lines: only goods in send a rate', () {
    final items = [
      VoucherItem(productId: 1, qty: d('2'), rate: d('10')),
      VoucherItem(productId: 1, qty: d('3'), rate: d('10'), stockIn: true),
    ];
    expect(items.first.toStockJson(), {'product_id': 1, 'direction': 'out', 'qty': '2.000'});
    expect(items.last.toStockJson()['rate'], isNotNull);
    expect(stockLinesSummary(items), '2 items · in 3 · out 2');
  });

  test('group natures of the server, and the expense ledgers they give', () {
    final groups = [
      AccountGroup.fromJson({'id': 1, 'name': 'Indirect Expenses', 'nature': 'expense'}),
      AccountGroup.fromJson({'id': 2, 'name': 'Capital', 'nature': 'liability'}),
    ];
    expect(groups.map((g) => g.nature), [GroupNature.expenses, GroupNature.liabilities]);
    final ledgers = [
      Ledger.fromJson({'id': 1, 'name': 'Rent', 'group_id': 1}),
      Ledger.fromJson({'id': 2, 'name': 'Owner', 'group_id': 2}),
    ];
    expect(ledgersOfNature(ledgers, groups, GroupNature.expenses).map((l) => l.name), ['Rent']);
  });

  test('a rate that is switched off stays on the line that has it', () {
    expect(ratesWith([d('0'), d('18')], d('12')), [d('0'), d('12'), d('18')]);
    expect(ratesWith([d('0'), d('18')], d('18')), hasLength(2));
  });

  test('return months and the layout of GSTR rows', () {
    expect(returnMonths(DateTime(2027, 1, 5), count: 3), ['2027-01', '2026-12', '2026-11']);
    expect(monthLabel('2026-12'), 'December 2026');
    final layout = RowLayout.of(const [
      ReportColumn('status', 'Result'),
      ReportColumn('supplier', 'Supplier'),
      ReportColumn('difference', 'Difference', ColType.money),
    ]);
    expect(layout.title.key, 'supplier');
    expect(layout.meta.map((c) => c.key), ['status']);
    final summary = RowLayout.of(reportByKey('gstr-3b')!.columns);
    expect((summary.title.key, summary.main?.key), ('name', 'taxable'));
  });

  test('backup texts', () {
    final r = {'company': 'Demo', 'kind': 'year', 'year': '2026-27', 'vouchers': 3, 'ledgers': 4, 'products': 5};
    expect(backupTitle(r), 'Backup of Demo, year 2026-27');
    expect(backupContents(r), '3 bills and vouchers, 4 ledgers, 5 products');
  });

  testWidgets('a billed challan can not be edited and links to its bill', (t) async {
    final v = Voucher.fromJson(
      _challan(1, billedIn: {'id': 8, 'voucher_type': 'sales', 'voucher_number': 'INV/8'}),
      VoucherType.deliveryChallan,
    );
    await show(
      t,
      const VoucherDetailScreen(type: VoucherType.deliveryChallan, id: 1),
      overrides: [voucherProvider((VoucherType.deliveryChallan, 1)).overrideWith((ref) async => v)],
    );
    expect(find.textContaining('Billed in INV/8'), findsOneWidget);
    expect(find.byTooltip('Edit'), findsNothing);
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    expect(find.text('Make sales bill'), findsNothing);
    expect(find.text('Cancel voucher'), findsNothing);
    expect(find.text('Delete voucher'), findsNothing);
  });

  testWidgets('only bills without problems go into the e-way bill file', (t) async {
    await show(
      t,
      const PortalBillsScreen(portal: GstPortal.eway, mode: PortalMode.generate),
      overrides: [gstPortalRepositoryProvider.overrideWithValue(_Portal()), appContextProvider.overrideWith(_Ctx.new)],
    );
    expect(find.text('PIN code of Missing Co is missing'), findsOneWidget);
    final boxes = t.widgetList<Checkbox>(find.byType(Checkbox)).toList();
    expect(boxes.where((b) => b.onChanged == null), hasLength(1));
    await t.tap(find.byType(Checkbox).at(1));
    await t.pumpAndSettle();
    expect(find.text('Make portal file (1)'), findsOneWidget);
  });
}
