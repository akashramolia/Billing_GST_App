import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/context/app_context.dart';
import '../../../core/files/file_service.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import '../../../core/network/paged.dart';
import 'voucher.dart';

class VoucherRepository {
  VoucherRepository(this._api, this._scope, this._files);
  final ApiClient _api;
  final CompanyScope _scope;
  final FileService _files;

  String _base(VoucherType t) => _scope.path('/${t.resource}');

  Future<Paged<Voucher>> list(VoucherType type, ListQuery q) async {
    final body = await _api.get(_base(type), query: {...q.toParams(), 'fy': _scope.fy.label});
    return Paged.fromJson(
      body is Map ? body.cast<String, dynamic>() : {'data': body},
      (j) => Voucher.fromJson(j, type),
    );
  }

  /// Raw audit entries (the History screen uses historyProvider).
  Future<List<Map<String, dynamic>>> history(int id) => _api.getList(_scope.path('/vouchers/$id/history'));

  Future<Voucher> get(VoucherType type, int id) async =>
      Voucher.fromJson(await _api.getData('${_base(type)}/$id'), type);

  Future<Voucher> create(Voucher v, String clientUuid) async =>
      Voucher.fromJson(await _api.postData(_base(v.type), data: v.toRequest(clientUuid: clientUuid)), v.type);

  Future<Voucher> update(Voucher v, String clientUuid) async => Voucher.fromJson(
    await _api.putData('${_base(v.type)}/${v.id}', data: v.toRequest(clientUuid: clientUuid)),
    v.type,
  );

  /// Server-side totals for an unsaved item voucher.
  Future<Voucher> calculate(Voucher v, String clientUuid) async => Voucher.fromJson(
    await _api.postData('${_base(v.type)}/calculate', data: v.toRequest(clientUuid: clientUuid)),
    v.type,
  );

  Future<Voucher> cancel(VoucherType type, int id, String reason) async =>
      Voucher.fromJson(await _api.postData('${_base(type)}/$id/cancel', data: {'reason': reason}), type);

  /// Permanently deletes the voucher (Akash, 17 Dec): postings and stock are removed by the server.
  Future<void> delete(VoucherType type, int id) => _api.delete('${_base(type)}/$id');

  /// Pre-filled, unsaved copy.
  Future<Voucher> duplicate(VoucherType type, int id) async => copyOf([await get(type, id)], type);

  /// Unsaved bill made from challans or proformas of one party (web module 26). The server checks them again on save.
  Future<Voucher> billFrom(List<VoucherLink> links, VoucherType bill) async =>
      copyOf([for (final l in links) await get(l.type, l.id)], bill, sources: links);

  /// Challans and proformas of one party that are not billed yet.
  Future<List<Voucher>> openSources(VoucherType bill, int partyId) async => [
    for (final t in bill.sources)
      ...Paged.fromJson(
        ((await _api.get(_base(t), query: {'open': 1, 'party_id': partyId, 'per_page': 100})) as Map)
            .cast<String, dynamic>(),
        (j) => Voucher.fromJson(j, t),
      ).items,
  ];

  /// A new voucher of [type] with the party and lines of [from].
  static Voucher copyOf(List<Voucher> from, VoucherType type, {List<VoucherLink> sources = const []}) {
    final v = from.first;
    final sameType = v.type == type;
    return Voucher(
      type: type,
      date: DateTime.now(),
      partyLedgerId: v.partyLedgerId,
      partyName: v.partyName,
      partyGstin: v.partyGstin,
      partyStateCode: v.partyStateCode,
      partyMobile: v.partyMobile,
      billingName: v.billingName,
      billingMobile: v.billingMobile,
      placeOfSupplyStateId: v.placeOfSupplyStateId,
      placeOfSupplyName: v.placeOfSupplyName,
      reverseCharge: v.reverseCharge,
      creditDays: v.creditDays,
      accountLedgerId: sameType ? v.accountLedgerId : null,
      accountLedgerName: sameType ? v.accountLedgerName : null,
      template: sameType ? v.template : null,
      narration: v.narration,
      financialNote: v.financialNote,
      reason: type == VoucherType.stockJournal ? v.reason : null,
      items: [
        for (final s in from)
          for (final i in s.items)
            if (!i.isOtherCharge) i.copy(),
      ],
      lines: v.lines,
      cashBankLedgerId: v.cashBankLedgerId,
      cashBankLedgerName: v.cashBankLedgerName,
      paymentMode: v.paymentMode,
      salesmanId: v.salesmanId,
      salesmanName: v.salesmanName,
      itcEligible: v.itcEligible,
      sources: sources,
    );
  }

  Future<String> shareLink(VoucherType type, int id) async {
    final data = await _api.postData('${_base(type)}/$id/share-link');
    return data.str('url', data.str('link'));
  }

  Future<File> pdf(Voucher v, {String? format, String copy = 'original'}) => _files.download(
    '${_base(v.type)}/${v.id}/pdf',
    '${v.type.label}_${v.number ?? v.id}_${v.partyName ?? ''}.pdf',
    query: {'format': format, 'copy': copy},
  );

  /// Posted sales invoices from [from] to [to] as an XML file to import into Tally
  /// (`GET /exports/tally-sales`, web task T-105). [voucherType] is the sales voucher type name
  /// in the user's Tally company; empty means the server default, `Sales`.
  Future<File> tallySalesXml({required DateTime from, required DateTime to, String? voucherType}) => _files.download(
    _scope.path('/exports/tally-sales'),
    tallySalesFileName(_scope.company.name, from, to),
    query: tallySalesQuery(from: from, to: to, voucherType: voucherType),
  );

  /// Masters and entries of any kind as one XML file (`GET /exports/books-xml`, web T-272).
  Future<File> booksXml(BooksXmlRequest r) => _files.download(
    _scope.path('/exports/books-xml'),
    booksXmlFileName(_scope.company.name, r),
    query: booksXmlQuery(r),
    receiveTimeout: kLongRequest,
  );

  /// The chosen [sheets] as one Excel file (`GET /exports/excel`, web T-280).
  Future<File> booksExcel({required DateTime from, required DateTime to, required List<String> sheets}) =>
      _files.download(
        _scope.path('/exports/excel'),
        'Data-Excel-${_fileSafe(_scope.company.name)}-${apiDate(DateTime.now())}.xlsx',
        query: {'from': apiDate(from), 'to': apiDate(to), 'sheets[]': sheets},
        receiveTimeout: kLongRequest,
      );
}

/// What the Export XML screen asks for. No [types] means masters only.
typedef BooksXmlRequest = ({
  DateTime from,
  DateTime to,
  List<VoucherType> types,
  bool masters,
  bool openings,
  bool ownTypes,
});

/// Query for `GET /exports/books-xml`.
Map<String, dynamic> booksXmlQuery(BooksXmlRequest r) => {
  if (r.types.isNotEmpty) ...{
    'from': apiDate(r.from),
    'to': apiDate(r.to),
    'types[]': [for (final t in r.types) t.key],
  },
  'masters': r.masters ? 1 : 0,
  'openings': r.masters && r.openings ? 1 : 0,
  'own_types': r.ownTypes ? 1 : 0,
};

/// Same name the server sends.
String booksXmlFileName(String company, BooksXmlRequest r) => r.types.isEmpty
    ? 'Masters-XML-${_fileSafe(company)}.xml'
    : 'Books-XML-${_fileSafe(company)}-${apiDate(r.from)}-to-${apiDate(r.to)}.xml';

/// Query for `GET /exports/tally-sales`.
Map<String, dynamic> tallySalesQuery({required DateTime from, required DateTime to, String? voucherType}) {
  final type = voucherType?.trim() ?? '';
  return {'from': apiDate(from), 'to': apiDate(to), if (type.isNotEmpty) 'voucher_type': type};
}

/// Same name the server sends: `Sales-XML-{Company}-{from}-to-{to}.xml`.
String tallySalesFileName(String company, DateTime from, DateTime to) =>
    'Sales-XML-${_fileSafe(company)}-${apiDate(from)}-to-${apiDate(to)}.xml';

String _fileSafe(String company) {
  final name = company.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  return name.isEmpty ? 'Company' : name;
}

final voucherRepositoryProvider = Provider(
  (ref) =>
      VoucherRepository(ref.watch(apiClientProvider), ref.watch(companyScopeProvider), ref.watch(fileServiceProvider)),
);

final voucherProvider = FutureProvider.autoDispose.family<Voucher, (VoucherType, int)>(
  (ref, k) => ref.watch(voucherRepositoryProvider).get(k.$1, k.$2),
);
