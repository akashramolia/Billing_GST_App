import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/context/app_context.dart';
import '../../../core/files/file_service.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import '../../../core/network/paged.dart';

/// The two government portals (web module 28).
enum GstPortal {
  eway('eway-bills', 'E-way bill'),
  einvoice('e-invoices', 'E-invoice');

  const GstPortal(this.resource, this.label);
  final String resource;
  final String label;
}

const kTransportModes = {1: 'Road', 2: 'Rail', 3: 'Air', 4: 'Ship'};
const kVehicleTypes = {'R': 'Regular', 'O': 'Over dimensional cargo'};

/// Why goods move on a delivery challan.
const kChallanTypes = {
  4: 'Job work',
  5: 'For own use',
  10: 'Line sales',
  11: 'Recipient not known',
  12: 'Exhibition or fair',
  8: 'Other',
};
const kPortalCancelReasons = {1: 'Duplicate', 2: 'Order cancelled', 3: 'Data entry mistake', 4: 'Other'};

/// Transport part of an e-way bill.
class TransportDetails {
  const TransportDetails({
    required this.id,
    this.mode = 1,
    this.distanceKm = 0,
    this.vehicleNo,
    this.vehicleType = 'R',
    this.transporterId,
    this.transporterName,
    this.docNo,
    this.docDate,
    this.subType,
    this.subTypeText,
  });
  final int id;
  final int mode;
  final int distanceKm;
  final String? vehicleNo;
  final String vehicleType;
  final String? transporterId;
  final String? transporterName;
  final String? docNo;
  final DateTime? docDate;
  final int? subType;
  final String? subTypeText;

  factory TransportDetails.fromJson(Map<String, dynamic> j) => TransportDetails(
    id: j.intOf('id'),
    mode: j.intOf('transport_mode', 1),
    distanceKm: j.intOf('distance_km'),
    vehicleNo: j.strOrNull('vehicle_no'),
    vehicleType: j.str('vehicle_type', 'R'),
    transporterId: j.strOrNull('transporter_id'),
    transporterName: j.strOrNull('transporter_name'),
    docNo: j.strOrNull('transport_doc_no'),
    docDate: j.dateOrNull('transport_doc_date'),
    subType: j.intOrNull('sub_type'),
    subTypeText: j.strOrNull('sub_type_text'),
  );

  /// "Road · GJ01AB1234 · 120 km"
  String get line => [
    kTransportModes[mode] ?? '',
    vehicleNo ?? docNo ?? transporterName ?? '',
    '$distanceKm km',
  ].where((s) => s.isNotEmpty).join(' · ');
}

/// A bill on one of the portal lists: waiting for its number, or in the register.
class PortalBill {
  const PortalBill({
    required this.voucherId,
    required this.voucherType,
    required this.number,
    required this.date,
    required this.party,
    required this.amount,
    this.gstin,
    this.problems = const [],
    this.transport,
    this.recordId,
    this.status,
    this.portalNumber,
    this.madeAt,
    this.validUntil,
  });
  final int voucherId;
  final String voucherType;
  final String number;
  final DateTime? date;
  final String party;
  final Decimal amount;
  final String? gstin;

  /// What must be corrected before the bill can go into a portal file.
  final List<String> problems;
  final TransportDetails? transport;

  /// Id, status and number (e-way bill number or IRN) of the register entry.
  final int? recordId;
  final String? status;
  final String? portalNumber;
  final DateTime? madeAt;
  final DateTime? validUntil;

  bool get isActive => status == 'active';

  factory PortalBill.fromJson(Map<String, dynamic> j, GstPortal portal, {required bool pending}) {
    final transport = pending ? j.mapOrNull('eway_bill') : (portal == GstPortal.eway ? j : null);
    return PortalBill(
      voucherId: j.intOf('voucher_id'),
      voucherType: j.str('voucher_type', 'sales'),
      number: j.str('voucher_number'),
      date: j.dateOrNull('date'),
      party: j.str('party_name'),
      gstin: j.strOrNull('gstin'),
      amount: j.dec('grand_total'),
      problems: [for (final p in j['problems'] is List ? j['problems'] as List : const []) '$p'],
      transport: transport == null ? null : TransportDetails.fromJson(transport),
      recordId: pending ? null : j.intOrNull('id'),
      status: pending ? null : j.strOrNull('status'),
      portalNumber: pending ? null : j.strOrNull(portal == GstPortal.eway ? 'number' : 'irn'),
      madeAt: j.dateOrNull(portal == GstPortal.eway ? 'generated_at' : 'ack_at')?.toLocal(),
      validUntil: j.dateOrNull('valid_until')?.toLocal(),
    );
  }
}

/// Saved user name of a portal; the password never comes back from the server.
class PortalLogin {
  const PortalLogin({required this.service, required this.saved, this.username});
  final String service;
  final bool saved;
  final String? username;
  factory PortalLogin.fromJson(Map<String, dynamic> j) =>
      PortalLogin(service: j.str('service'), saved: j.boolOf('saved'), username: j.strOrNull('username'));

  String get title => service == 'eway' ? 'E-way bill portal' : 'E-invoice portal';
}

class GstPortalRepository {
  GstPortalRepository(this._api, this._scope, this._files);
  final ApiClient _api;
  final CompanyScope _scope;
  final FileService _files;

  String _base(GstPortal p) => _scope.path('/${p.resource}');

  /// Bills without a number yet. [all]: also goods below the e-way bill value limit.
  Future<Paged<PortalBill>> pending(GstPortal p, ListQuery q, {bool all = false}) =>
      _list(p, '${_base(p)}/pending', {...q.toParams(), if (all) 'all': 1}, pending: true);

  Future<Paged<PortalBill>> register(GstPortal p, ListQuery q, {String? status}) =>
      _list(p, _base(p), {...q.toParams(), 'status': status}, pending: false);

  Future<Paged<PortalBill>> _list(GstPortal p, String path, Map<String, dynamic> query, {required bool pending}) async {
    final body = await _api.get(path, query: query);
    return Paged.fromJson((body as Map).cast<String, dynamic>(), (j) => PortalBill.fromJson(j, p, pending: pending));
  }

  /// The JSON file with the chosen bills, to upload on the portal.
  Future<File> portalFile(GstPortal p, List<int> voucherIds) => _files.downloadPost(
    '${_base(p)}/file',
    '${p == GstPortal.eway ? 'eway-bills' : 'e-invoices'}-${DateTime.now().millisecondsSinceEpoch}.json',
    data: {'voucher_ids': voucherIds},
  );

  Future<void> saveTransport(int voucherId, Map<String, dynamic> body) =>
      _api.postData(_base(GstPortal.eway), data: {'voucher_id': voucherId, ...body});

  Future<void> saveEwayNumber(int id, String number, {DateTime? madeAt}) => _api.postData(
    '${_base(GstPortal.eway)}/$id/number',
    data: {'number': number, 'generated_at': ?madeAt?.toIso8601String()},
  );

  Future<void> saveIrn(int voucherId, {required String irn, String? ackNo, DateTime? ackAt}) => _api.postData(
    _base(GstPortal.einvoice),
    data: {'voucher_id': voucherId, 'irn': irn, 'ack_no': ?ackNo, 'ack_at': ?ackAt?.toIso8601String()},
  );

  /// Reads the portal's answer file: {added, skipped: [text]}.
  Future<Map<String, dynamic>> importAnswer(File file) =>
      _api.upload('${_base(GstPortal.einvoice)}/import', 'file', file);

  Future<void> cancel(GstPortal p, int id, int reason, String? note) =>
      _api.postData('${_base(p)}/$id/cancel', data: {'reason': reason, 'note': ?note});

  Future<File> ewayPdf(int id, String number) =>
      _files.download('${_base(GstPortal.eway)}/$id/pdf', 'eway-bill-$number.pdf');

  Future<List<PortalLogin>> logins() async =>
      (await _api.getList(_scope.path('/portal-logins'))).map(PortalLogin.fromJson).toList();

  Future<void> saveLogin(String service, String username, String password) =>
      _api.putData(_scope.path('/portal-logins/$service'), data: {'username': username, 'password': password});

  Future<void> removeLogin(String service) => _api.delete(_scope.path('/portal-logins/$service'));
}

final gstPortalRepositoryProvider = Provider(
  (ref) => GstPortalRepository(
    ref.watch(apiClientProvider),
    ref.watch(companyScopeProvider),
    ref.watch(fileServiceProvider),
  ),
);

final portalLoginsProvider = FutureProvider.autoDispose<List<PortalLogin>>(
  (ref) => ref.watch(gstPortalRepositoryProvider).logins(),
);
