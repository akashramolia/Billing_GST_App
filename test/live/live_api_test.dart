// Live API smoke test: runs the app's own data layer (repositories, models,
// request builders) against a real backend. Skipped unless LIVE_API_URL is set:
//
//   LIVE_API_URL=https://aristo.org.in/billing/api/v1 flutter test test/live
//
// With LIVE_EMAIL + LIVE_PASSWORD it logs in to that (email-verified) test
// account and deletes its test company at the end. Without them it registers a
// throwaway account and deletes the account at the end (needs a server that
// does not require email verification). No credentials are stored or printed.
@Tags(['live'])
library;

import 'dart:io';
import 'dart:math';

import 'package:aristo_billing/core/context/app_context.dart';
import 'package:aristo_billing/core/data/crud_repository.dart';
import 'package:aristo_billing/core/files/file_service.dart';
import 'package:aristo_billing/core/network/api_client.dart';
import 'package:aristo_billing/core/network/app_failure.dart';
import 'package:aristo_billing/core/network/json.dart';
import 'package:aristo_billing/core/network/paged.dart';
import 'package:aristo_billing/features/auth/data/auth_repository.dart';
import 'package:aristo_billing/features/company/data/company.dart';
import 'package:aristo_billing/features/company/data/company_repository.dart';
import 'package:aristo_billing/features/masters/data/models.dart';
import 'package:aristo_billing/features/reports/data/report_catalog.dart';
import 'package:aristo_billing/features/reports/data/report_repository.dart';
import 'package:aristo_billing/features/vouchers/data/voucher.dart';
import 'package:aristo_billing/features/vouchers/data/voucher_repository.dart';
import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_test/flutter_test.dart';

final _base = Platform.environment['LIVE_API_URL'];

Decimal d(String s) => Decimal.parse(s);

String _uuid() {
  final r = Random.secure();
  String h(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
  return '${h(8)}-${h(4)}-4${h(3)}-${(8 + r.nextInt(4)).toRadixString(16)}${h(3)}-${h(12)}';
}

void main() {
  if (_base == null) {
    test('live API (set LIVE_API_URL to run)', () {}, skip: 'LIVE_API_URL not set');
    return;
  }

  String? token;
  final dio = Dio(BaseOptions(baseUrl: _base!, headers: {'Accept': 'application/json'}));
  // Honour HTTPS_PROXY and an optional extra CA bundle (LIVE_CA_BUNDLE) for CI/proxied runs.
  dio.httpClientAdapter = IOHttpClientAdapter(
    createHttpClient: () {
      final ca = Platform.environment['LIVE_CA_BUNDLE'];
      final ctx = SecurityContext(withTrustedRoots: true);
      if (ca != null) ctx.setTrustedCertificates(ca);
      return HttpClient(context: ctx)..findProxy = HttpClient.findProxyFromEnvironment;
    },
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (o, h) {
        if (token != null) o.headers['Authorization'] = 'Bearer $token';
        h.next(o);
      },
    ),
  );
  final api = ApiClient(dio);
  final files = FileService(api);
  final auth = AuthRepository(api);
  final companies = CompanyRepository(api);
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final loginEmail = Platform.environment['LIVE_EMAIL'];
  final password = Platform.environment['LIVE_PASSWORD'] ?? 'Live!${_uuid()}';
  int? companyId;

  late CompanyScope scope;
  late CrudRepository<Ledger> ledgers;
  late CrudRepository<Ledger> clients;
  late CrudRepository<Ledger> suppliers;
  late CrudRepository<Product> products;
  late VoucherRepository vouchers;
  late Ledger client;
  late Ledger supplier;
  late Ledger cash;
  late Product product;
  Voucher? sale;

  Future<T> step<T>(String name, Future<T> Function() run) async {
    try {
      try {
        return await run();
      } on ServerFailure {
        // Shared hosting answers 500/503 now and then under bursts; retry once.
        await Future<void>.delayed(const Duration(seconds: 3));
        return await run();
      }
    } on AppFailure catch (e) {
      fail('$name → ${e.runtimeType}: ${e.message}${e is ValidationFailure ? ' ${e.fieldErrors}' : ''}');
    }
  }

  setUpAll(() async {
    if (loginEmail != null) {
      token = (await step('login', () => auth.login(loginEmail, password))).token;
      return;
    }
    final r = await step(
      'register',
      () => auth.register(
        name: 'Live Test',
        businessName: 'Live Test $stamp',
        email: 'live-test-$stamp@example.com',
        mobile: '9${(stamp % 1000000000).toString().padLeft(9, '0')}',
        password: password,
      ),
    );
    token = r.token;
  });

  tearDownAll(() async {
    if (token == null) return;
    try {
      if (loginEmail != null) {
        if (companyId != null) await companies.delete(companyId!);
        await auth.logout();
      } else {
        await auth.deleteAccount(password);
      }
    } catch (_) {}
  });

  test('lookups', () async {
    expect(await api.getList('/states'), isNotEmpty);
    expect(await api.getList('/units'), isNotEmpty);
    expect(((await api.get('/gst-rates')) as Map)['data'], contains('18.00'));
    expect(await api.getList('/invoice-templates'), hasLength(greaterThanOrEqualTo(3)));
    expect((await auth.me()).email, isNotEmpty);
  });

  test('company + financial year', () async {
    final states = await api.getList('/states');
    final gujarat = states.firstWhere((s) => s.str('gst_code') == '24');
    // Reuse one test company per account so repeated runs don't pile up companies.
    final existing = (await companies.list()).where((c) => c.name.startsWith('Live Co')).firstOrNull;
    final Company company =
        existing ??
        await step<Company>(
          'create company',
          () => companies.create({
            'name': 'Live Co $stamp',
            'address': '1 Test Road',
            'state_id': gujarat.intOf('id'),
            'gstin': '',
            'pan': '',
            'mobile': '9876543210',
            'email': '',
            'pincode': '380001',
            'books_begin_date': '2026-04-01',
          }),
        );
    if (existing == null) companyId = company.id;
    expect(company.stateCode, '24');
    final years = await companies.financialYears(company.id);
    expect(years, isNotEmpty);
    final fy = years.firstWhere((y) => y.label == '2026-27', orElse: () => years.first);
    scope = CompanyScope(company: company, fy: fy);
    CrudRepository<T> repo<T>(String r, T Function(Map<String, dynamic>) f) => CrudRepository<T>(api, scope, r, f);
    ledgers = repo('ledgers', Ledger.fromJson);
    clients = repo('clients', Ledger.fromJson);
    suppliers = repo('suppliers', Ledger.fromJson);
    products = repo('products', Product.fromJson);
    vouchers = VoucherRepository(api, scope, files);

    final settings = await api.getData(scope.path('/settings'));
    expect(settings.boolOf('allow_negative_stock', true), isFalse);
    final saved = await step(
      'settings',
      () => api.putData(scope.path('/settings'), data: {'invoice_terms': 'Live terms', 'show_discount_column': false}),
    );
    expect(saved.str('invoice_terms'), 'Live terms');
    final series = await api.getList(scope.path('/voucher-series'), query: {'financial_year_id': fy.id});
    expect(series, isNotEmpty);
  });

  test('masters', () async {
    final groups = AccountGroup.buildTree(
      (await api.getList(scope.path('/groups'), query: {'tree': 1})).map(AccountGroup.fromJson).toList(),
    );
    expect(AccountGroup.flatten(groups).length, greaterThan(10));
    final cashLedgers = await ledgers.all(filters: {'group_key': 'cash_in_hand'});
    expect(cashLedgers, isNotEmpty);
    cash = cashLedgers.first;
    expect(await ledgers.all(filters: {'group_key': 'sales'}), isNotEmpty);
    expect(await ledgers.all(filters: {'group_key': 'purchase'}), isNotEmpty);

    final states = await api.getList('/states');
    final gj = states.firstWhere((s) => s.str('gst_code') == '24').intOf('id');
    final mh = states.firstWhere((s) => s.str('gst_code') == '27').intOf('id');
    client = await step(
      'client',
      () => clients.create({
        'name': 'Live Client $stamp',
        'opening_balance': '0.00',
        'opening_type': 'dr',
        'address': 'A',
        'state_id': gj,
        'mobile': '9876500001',
        'credit_days': 15,
        'city': 'Ahmedabad',
      }),
    );
    expect(client.partyType, 'customer');
    supplier = await step(
      'supplier',
      () => suppliers.create({
        'name': 'Live Supplier $stamp',
        'opening_balance': '0.00',
        'opening_type': 'cr',
        'state_id': mh,
        'city': 'Mumbai',
      }),
    );
    final units = await api.getList(scope.path('/units'));
    final cat = await step('category', () => api.postData(scope.path('/categories'), data: {'name': 'Pens $stamp'}));
    product = await step(
      'product',
      () => products.create({
        'name': 'Live Pen $stamp',
        'code': 'P$stamp',
        'category_id': cat.intOf('id'),
        'type': 'goods',
        'unit_id': units.first.intOf('id'),
        'hsn_sac': '9608',
        'gst_rate': '18.00',
        'purchase_rate': '60.00',
        'sales_rate': '100.00',
        'rate_includes_tax': false,
        'opening_qty': '5.000',
        'opening_rate': '60.00',
        'min_stock_alert': '2.000',
        'is_active': true,
      }),
    );
    expect(product.hsn, '9608');
    expect(product.salesRate, d('100'));
    expect(product.minStock, d('2'));
    final fetched = await clients.get(client.id);
    expect(fetched.creditDays, 15);
    final page = await products.list(ListQuery(search: 'Live Pen $stamp'));
    expect(page.items.single.id, product.id);
  });

  test('purchase (inter-state) then sales (intra-state) with calculate', () async {
    final purchase = await step(
      'purchase',
      () => vouchers.create(
        Voucher(
          type: VoucherType.purchase,
          date: DateTime(2026, 12, 10),
          partyLedgerId: supplier.id,
          billNo: 'SB-$stamp',
          billDate: DateTime(2026, 12, 9),
          items: [VoucherItem(productId: product.id, qty: d('20'), rate: d('60'), gstRate: d('18'))],
        ),
        _uuid(),
      ),
    );
    expect(purchase.isInterState, isTrue);
    expect(purchase.igst, d('216'));
    expect(purchase.billNo, 'SB-$stamp');

    final draft = Voucher(
      type: VoucherType.sales,
      date: DateTime(2026, 12, 15),
      partyLedgerId: client.id,
      placeOfSupplyStateId: (await api.getList('/states')).firstWhere((s) => s.str('gst_code') == '24').intOf('id'),
      creditDays: 15,
      template: 'modern',
      items: [VoucherItem(productId: product.id, qty: d('3'), rate: d('100'), discountPct: d('10'), gstRate: d('18'))],
    );
    final calc = await step('calculate', () => vouchers.calculate(draft, _uuid()));
    expect(calc.taxable, d('270'));
    expect(calc.cgst, d('24.30'));
    expect(calc.grandTotal, d('319'));

    final uuid = _uuid();
    sale = await step('sales', () => vouchers.create(draft, uuid));
    expect(sale!.number, isNotEmpty);
    expect(sale!.items.single.taxable, d('270'));
    expect(sale!.roundOff, d('0.40'));
    final replay = await vouchers.create(draft, uuid);
    expect(replay.id, sale!.id, reason: 'client_uuid replay returns the same voucher');

    final list = await vouchers.list(VoucherType.sales, const ListQuery());
    expect(list.items.map((v) => v.id), contains(sale!.id));
    final got = await vouchers.get(VoucherType.sales, sale!.id!);
    expect(got.partyName, 'Live Client $stamp');
  });

  test('negative stock is blocked by default', () async {
    try {
      await vouchers.create(
        Voucher(
          type: VoucherType.sales,
          date: DateTime(2026, 12, 15),
          partyLedgerId: client.id,
          items: [VoucherItem(productId: product.id, qty: d('9999'), rate: d('1'), gstRate: d('18'))],
        ),
        _uuid(),
      );
      fail('expected a 422');
    } on AppFailure catch (e) {
      expect(e, isA<ValidationFailure>());
    }
  });

  test('receipt against the bill, payment, journal, credit note', () async {
    final bills = await api.getList(scope.path('/clients/${client.id}/outstanding'));
    final bill = bills.firstWhere((b) => b.str('bill_no') == sale!.number);
    expect(bill.dec('pending'), d('319'));
    final receipt = await step(
      'receipt',
      () => vouchers.create(
        Voucher(
          type: VoucherType.receipt,
          date: DateTime(2026, 12, 16),
          cashBankLedgerId: cash.id,
          paymentMode: 'cash',
          lines: [
            LedgerLine(
              ledgerId: client.id,
              amount: d('319'),
              allocations: [BillAllocation(type: 'against', billReferenceId: bill.intOf('id'), amount: d('319'))],
            ),
          ],
        ),
        _uuid(),
      ),
    );
    expect(receipt.amount, d('319'));
    expect(receipt.lines.single.ledgerId, client.id);

    await step(
      'payment',
      () => vouchers.create(
        Voucher(
          type: VoucherType.payment,
          date: DateTime(2026, 12, 16),
          cashBankLedgerId: cash.id,
          paymentMode: 'upi',
          referenceNo: 'UTR$stamp',
          lines: [
            LedgerLine(
              ledgerId: supplier.id,
              amount: d('500'),
              allocations: [BillAllocation(type: 'on_account', amount: d('500'))],
            ),
          ],
        ),
        _uuid(),
      ),
    );

    final expenses = await ledgers.all(filters: {'group_key': 'indirect_expenses'});
    final journal = await step(
      'journal',
      () => vouchers.create(
        Voucher(
          type: VoucherType.journal,
          date: DateTime(2026, 12, 17),
          narration: 'Live journal',
          lines: [
            LedgerLine(isDebit: true, ledgerId: expenses.isEmpty ? supplier.id : expenses.first.id, amount: d('100')),
            LedgerLine(isDebit: false, ledgerId: cash.id, amount: d('100')),
          ],
        ),
        _uuid(),
      ),
    );
    expect(journal.lines, hasLength(2));

    final cn = await step(
      'credit note',
      () => vouchers.create(
        Voucher(
          type: VoucherType.creditNote,
          date: DateTime(2026, 12, 18),
          partyLedgerId: client.id,
          originalVoucherId: sale!.id,
          reason: 'Sales return',
          items: [VoucherItem(productId: product.id, qty: d('1'), rate: d('90'), gstRate: d('18'))],
        ),
        _uuid(),
      ),
    );
    expect(cn.taxable, d('90'));
  });

  test('voucher actions: duplicate, share link, pdf, history, cancel', () async {
    final dup = await step('duplicate', () => vouchers.duplicate(VoucherType.sales, sale!.id!));
    expect(dup.id, isNull);
    expect(dup.items, isNotEmpty);
    final url = await step('share', () => vouchers.shareLink(VoucherType.sales, sale!.id!));
    expect(url, startsWith('http'));
    for (final format in ['classic', 'modern', 'compact']) {
      final res = await dio.get<List<int>>(
        scope.path('/sales-invoices/${sale!.id}/pdf'),
        queryParameters: {'format': format, 'copy': 'duplicate'},
        options: Options(responseType: ResponseType.bytes),
      );
      expect(String.fromCharCodes(res.data!.take(4)), '%PDF', reason: format);
    }
    final xml = await step(
      'tally xml',
      () => dio.get<List<int>>(
        scope.path('/exports/tally-sales'),
        queryParameters: tallySalesQuery(from: DateTime(2026, 4, 1), to: DateTime(2027, 3, 31)),
        options: Options(responseType: ResponseType.bytes),
      ),
    );
    expect(xml.data!.take(2), [0xFF, 0xFE], reason: 'Tally XML is UTF-16LE with a byte order mark');
    final everything = await step(
      'books xml',
      () => dio.get<List<int>>(
        scope.path('/exports/books-xml'),
        queryParameters: booksXmlQuery((
          from: DateTime(2026, 4, 1),
          to: DateTime(2027, 3, 31),
          types: VoucherType.values,
          masters: true,
          openings: true,
          ownTypes: false,
        )),
        options: Options(responseType: ResponseType.bytes),
      ),
    );
    final file = File('${Directory.systemTemp.createTempSync('aristo').path}/books.xml')
      ..writeAsBytesSync(everything.data!);
    final checked = await step(
      'check books xml',
      () => api.upload(scope.path('/imports'), 'file', file, fields: {'type': 'books_xml', 'openings': 1}),
    );
    final summary = (checked['summary'] as Map).cast<String, dynamic>();
    expect(summary['kinds'], isNotEmpty);
    expect(summary['valid'], 0, reason: 'its own entries are already in the books');
    expect(await vouchers.history(sale!.id!), isNotEmpty);
    final extra = await vouchers.create(
      Voucher(
        type: VoucherType.sales,
        date: DateTime(2026, 12, 19),
        partyLedgerId: client.id,
        items: [VoucherItem(productId: product.id, qty: d('1'), rate: d('100'), gstRate: d('18'))],
      ),
      _uuid(),
    );
    final cancelled = await step('cancel', () => vouchers.cancel(VoucherType.sales, extra.id!, 'Live test'));
    expect(cancelled.isCancelled, isTrue);
  });

  test('every catalogue report runs and parses', () async {
    final reports = ReportRepository(api, scope, files);
    final failures = <String>[];
    for (final def in kReports) {
      try {
        final r = await step(def.key, () => reports.run(def, {'from': '2026-04-01', 'to': '2027-03-31'}));
        expect(r.columns, isNotEmpty, reason: def.key);
      } on TestFailure catch (e) {
        failures.add(e.message ?? def.key);
      }
    }
    expect(failures, isEmpty);
    final sr = await reports.run(kReports.firstWhere((r) => r.key == 'sales-register'), {
      'from': '2026-12-01',
      'to': '2026-12-31',
    });
    expect(sr.rows, isNotEmpty);
  });

  test('dashboard', () async {
    final dash = await step('dashboard', () => api.getData(scope.path('/dashboard'), query: scope.fyParam));
    final tiles = {for (final t in dash.listOfMaps('tiles')) t.str('key'): t['value']};
    expect(tiles.keys, containsAll(['today_sales', 'month_sales', 'receivables', 'cash_bank', 'low_stock']));
    expect(dash.mapOrNull('charts')?.listOfMaps('monthly_sales').first.containsKey('sales'), isTrue);
  });

  test('import template + upload', () async {
    Future<Response<List<int>>> get() =>
        dio.get<List<int>>('/import-templates/clients', options: Options(responseType: ResponseType.bytes));
    Response<List<int>> res;
    try {
      res = await get();
    } on DioException {
      await Future<void>.delayed(const Duration(seconds: 3));
      res = await get();
    }
    expect(res.data!.take(2), [0x50, 0x4b], reason: 'xlsx is a zip');
    final dir = await Directory.systemTemp.createTemp('live');
    final file = File('${dir.path}/clients.xlsx')..writeAsBytesSync(res.data!);
    final created = await step(
      'import upload',
      () => api.upload(
        scope.path('/imports'),
        'file',
        file,
        fields: {'type': 'clients', 'mode': 'valid_only', 'on_existing': 'skip'},
      ),
    );
    expect(created.intOrNull('id'), isNotNull);
    expect(created.mapOrNull('summary'), isNotNull);
  });
}
