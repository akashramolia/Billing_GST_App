// The documents, GST returns and portal lists of APP-NDC / APP-GST / APP-EWB against a real backend.
// Needs a test login (its first company is used and gets a few test documents):
//
//   LIVE_API_URL=http://localhost:8000/api/v1 LIVE_EMAIL=… LIVE_PASSWORD=… flutter test test/live/new_documents_live_test.dart
@Tags(['live'])
library;

import 'dart:io';

import 'package:aristo_billing/core/context/app_context.dart';
import 'package:aristo_billing/core/data/crud_repository.dart';
import 'package:aristo_billing/core/files/file_service.dart';
import 'package:aristo_billing/core/network/api_client.dart';
import 'package:aristo_billing/core/network/paged.dart';
import 'package:aristo_billing/features/company/data/company_repository.dart';
import 'package:aristo_billing/features/gst_portal/data/gst_portal.dart';
import 'package:aristo_billing/features/masters/data/master_repositories.dart';
import 'package:aristo_billing/features/masters/data/models.dart';
import 'package:aristo_billing/features/reports/data/report_catalog.dart';
import 'package:aristo_billing/features/reports/data/report_repository.dart';
import 'package:aristo_billing/features/vouchers/data/voucher.dart';
import 'package:aristo_billing/features/vouchers/data/voucher_repository.dart';
import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

void main() {
  final env = Platform.environment;
  if (env['LIVE_API_URL'] == null || env['LIVE_EMAIL'] == null) {
    test('live documents (set LIVE_API_URL and LIVE_EMAIL to run)', () {}, skip: 'not set');
    return;
  }
  final dio = Dio(BaseOptions(baseUrl: env['LIVE_API_URL']!, headers: {'Accept': 'application/json'}));
  final api = ApiClient(dio);
  final files = FileService(api);
  late CompanyScope scope;
  late VoucherRepository vouchers;
  late GstPortalRepository portal;
  late Ledger client, supplier, cash, expense, asset;
  late Product goods;
  final date = DateTime.now();

  Decimal d(String s) => Decimal.parse(s);
  Future<Voucher> save(Voucher v) => vouchers.create(v, const Uuid().v4());
  VoucherItem line(String qty) => VoucherItem(productId: goods.id, qty: d(qty), rate: d('100'), gstRate: goods.gstRate);

  setUpAll(() async {
    final login = await api.postData(
      '/auth/login',
      data: {'email': env['LIVE_EMAIL'], 'password': env['LIVE_PASSWORD'], 'device_name': 'live test'},
    );
    dio.options.headers['Authorization'] = 'Bearer ${login['token']}';
    final companies = CompanyRepository(api);
    final company = (await companies.list()).first;
    final years = await companies.financialYears(company.id);
    scope = CompanyScope(company: company, fy: years.firstWhere((y) => y.contains(date)));
    vouchers = VoucherRepository(api, scope, files);
    portal = GstPortalRepository(api, scope, files);
    final ledgers = CrudRepository<Ledger>(api, scope, 'ledgers', Ledger.fromJson);
    client = (await CrudRepository<Ledger>(
      api,
      scope,
      'clients',
      Ledger.fromJson,
    ).all()).firstWhere((l) => l.gstin != null);
    supplier = (await CrudRepository<Ledger>(api, scope, 'suppliers', Ledger.fromJson).all()).first;
    cash = (await ledgers.all(filters: {'group_key': 'cash_in_hand'})).first;
    asset =
        (await ledgers.all(filters: {'group_key': 'fixed_assets'})).firstOrNull ??
        await ledgers.create({
          'name': 'Computers ${date.millisecondsSinceEpoch}',
          'group_id': (await CrudRepository<AccountGroup>(
            api,
            scope,
            'groups',
            AccountGroup.fromJson,
          ).all()).firstWhere((g) => g.name == 'Fixed Assets').id,
        });
    // The nature of the group decides which ledgers a GST expense offers.
    final groups = await CrudRepository<AccountGroup>(api, scope, 'groups', AccountGroup.fromJson).all();
    expense = ledgersOfNature(await ledgers.all(filters: {'active': 1}), groups, GroupNature.expenses).first;
    goods = (await CrudRepository<Product>(
      api,
      scope,
      'products',
      Product.fromJson,
    ).all()).firstWhere((p) => !p.isService && (p.currentStock ?? Decimal.zero) > d('5'));
  });

  test('two challans become one sales bill', () async {
    Voucher challan() => Voucher(
      type: VoucherType.deliveryChallan,
      date: date,
      partyLedgerId: client.id,
      placeOfSupplyStateId: client.stateId,
      items: [line('1')],
    );
    final a = await save(challan());
    final b = await save(challan());
    expect(a.type, VoucherType.deliveryChallan);
    expect(a.canBeBilled, isTrue);
    final open = await vouchers.openSources(VoucherType.sales, client.id);
    expect(open.map((v) => v.id), containsAll([a.id, b.id]));

    final links = [
      for (final v in [a, b]) VoucherLink(id: v.id!, type: v.type, number: v.number!),
    ];
    final draft = await vouchers.billFrom(links, VoucherType.sales);
    expect(draft.items, hasLength(2));
    expect(draft.items.first.productName, isNotEmpty);
    final bill = await save(draft);
    expect(bill.sources.map((s) => s.id), unorderedEquals([a.id, b.id]));
    final billed = await vouchers.get(VoucherType.deliveryChallan, a.id!);
    expect(billed.billedIn?.id, bill.id);
    expect(billed.isReadOnly, isTrue);

    // An edit without the challans keeps them; deleting the bill opens them again.
    final edited = await vouchers.update(
      (await vouchers.get(VoucherType.sales, bill.id!))..narration = 'x',
      const Uuid().v4(),
    );
    expect(edited.sources, hasLength(2));
    await vouchers.delete(VoucherType.sales, bill.id!);
    expect((await vouchers.get(VoucherType.deliveryChallan, a.id!)).canBeBilled, isTrue);
    for (final v in [a, b]) {
      await vouchers.delete(v.type, v.id!);
    }
  });

  test('proforma and purchase challan', () async {
    for (final (type, party) in [(VoucherType.proforma, client), (VoucherType.purchaseChallan, supplier)]) {
      final v = await save(
        Voucher(
          type: type,
          date: date,
          partyLedgerId: party.id,
          placeOfSupplyStateId: party.stateId,
          billNo: type == VoucherType.purchaseChallan ? 'SC-1' : null,
          items: [line('2')],
        ),
      );
      expect(v.type, type);
      expect(v.amount, greaterThan(d('200')));
      expect(v.postings, isEmpty);
      if (type == VoucherType.purchaseChallan) expect(v.billNo, 'SC-1');
      expect((await vouchers.duplicate(type, v.id!)).items.single.productName, isNotEmpty);
      expect((await vouchers.list(type, const ListQuery())).items.map((x) => x.id), contains(v.id));
      await vouchers.delete(type, v.id!);
    }
  });

  test('stock voucher in and out', () async {
    final v = await save(
      Voucher(
        type: VoucherType.stockJournal,
        date: date,
        reason: 'Damaged',
        items: [
          VoucherItem(productId: goods.id, qty: d('1')),
          VoucherItem(productId: goods.id, qty: d('3'), rate: d('50'), stockIn: true),
        ],
      ),
    );
    expect(v.reason, 'Damaged');
    expect(v.items.map((i) => i.stockIn), [false, true]);
    expect(v.items.last.rate, d('50'));
    final again = await vouchers.update(v, const Uuid().v4());
    expect(again.items, hasLength(2));
    await vouchers.delete(v.type, v.id!);
  });

  test('GST expense and fixed asset, paid or on credit', () async {
    final paid = await save(
      Voucher(
        type: VoucherType.gstExpense,
        date: date,
        cashBankLedgerId: cash.id,
        items: [VoucherItem(ledgerId: expense.id, rate: d('1000'), gstRate: d('18'), description: 'Repair')],
      ),
    );
    expect(paid.amount, d('1180'));
    expect(paid.items.single.rate, d('1000'), reason: 'the amount before GST, for the edit form');
    expect(paid.items.single.productName, expense.name);
    expect((await vouchers.update(paid, const Uuid().v4())).amount, d('1180'));
    final onCredit = await save(
      Voucher(
        type: VoucherType.assetPurchase,
        date: date,
        partyLedgerId: supplier.id,
        placeOfSupplyStateId: supplier.stateId,
        billNo: 'FA-${date.millisecondsSinceEpoch}',
        billDate: date,
        itcEligible: false,
        items: [VoucherItem(ledgerId: asset.id, rate: d('5000'), gstRate: d('18'))],
      ),
    );
    expect(onCredit.itcEligible, isFalse);
    expect(onCredit.amount, d('5900'));
    for (final v in [paid, onCredit]) {
      await vouchers.delete(v.type, v.id!);
    }
  });

  test('GST returns and registers', () async {
    final reports = ReportRepository(api, scope, files);
    for (final key in ['gstr-1', 'gstr-3b', 'gstr-2a', 'gstr-2b', 'eway-bill-register', 'e-invoice-register']) {
      final r = await reports.run(reportByKey(key)!, {
        'return_month': '${date.year}-${date.month.toString().padLeft(2, '0')}',
      });
      expect(r.columns, isNotEmpty, reason: key);
      if (key.startsWith('gstr')) expect(r.periodLabel, isNotNull, reason: key);
    }
    final b2b = await reports.run(reportByKey('gstr-1')!, {'return_table': 'b2b'});
    expect(b2b.columns.map((c) => c.key), contains('gstin'));
    await reports.run(reportByKey('sales-register-salesman')!, const {});
  });

  test('salesmen, GST rates and logins', () async {
    final salesmen = CrudRepository<Salesman>(api, scope, 'salesmen', Salesman.fromJson);
    final s = await salesmen.create({'name': 'Live ${date.millisecondsSinceEpoch}', 'mobile': null, 'is_active': true});
    expect((await salesmen.update(s.id, {'name': s.name, 'is_active': false})).isActive, isFalse);
    await salesmen.delete(s.id);
    final rates = CrudRepository<GstTaxRate>(api, scope, 'gst-rates', GstTaxRate.fromJson);
    expect((await rates.all()).map((r) => r.rate), contains(d('18')));
    expect((await portal.logins()).map((l) => l.service), ['eway', 'einvoice']);
  });

  test('e-way bill: transport, number, cancel', () async {
    final v = await save(
      Voucher(
        type: VoucherType.sales,
        date: date,
        partyLedgerId: client.id,
        placeOfSupplyStateId: client.stateId,
        items: [line('1')],
      ),
    );
    await portal.saveTransport(v.id!, {
      'transport_mode': 1,
      'distance_km': 120,
      'vehicle_no': 'GJ01AB1234',
      'vehicle_type': 'R',
    });
    final waiting = (await portal.pending(
      GstPortal.eway,
      const ListQuery(perPage: 100),
      all: true,
    )).items.firstWhere((b) => b.voucherId == v.id);
    expect(waiting.transport?.vehicleNo, 'GJ01AB1234');
    final number = '${date.millisecondsSinceEpoch}'.padLeft(12, '1').substring(1);
    await portal.saveEwayNumber(waiting.transport!.id, number);
    final active = (await portal.register(
      GstPortal.eway,
      const ListQuery(),
      status: 'active',
    )).items.firstWhere((b) => b.voucherId == v.id);
    expect(active.portalNumber, number);
    expect(active.validUntil, isNotNull);
    expect((await vouchers.get(VoucherType.sales, v.id!)).ewayBillNumber, number);
    await portal.cancel(GstPortal.eway, active.recordId!, 2, null);
    expect((await vouchers.get(VoucherType.sales, v.id!)).ewayBillNumber, isNull);
    await portal.pending(GstPortal.einvoice, const ListQuery());
  });
}
