import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/context/app_context.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import 'voucher.dart';

/// A purchase bill read from the supplier's PDF (web T-247). The server stores nothing until it is saved:
/// the app keeps this draft, changes it and sends the whole of it back.
class BillDraft {
  BillDraft(Map<String, dynamic> raw) : raw = {...raw}, lines = raw.listOfMaps('items').map(BillLine.new).toList();

  final Map<String, dynamic> raw;
  final List<BillLine> lines;

  Map<String, dynamic> get supplier => raw.mapOrNull('supplier') ?? const {};
  String get supplierName => supplier.str('name');
  String get gstin => supplier.str('gstin');
  String get billNo => raw.str('bill_no');
  DateTime? get billDate => raw.dateOrNull('bill_date');
  DateTime? get date => raw.dateOrNull('date');

  /// Total printed on the PDF; null when none was found.
  String? get printedTotal => raw.mapOrNull('printed')?.strOrNull('total');

  void setSupplier(String key, String value) => raw['supplier'] = {...supplier, key: value.trim()};

  void setDate(String key, DateTime? d) => raw[key] = d == null ? null : apiDate(d);

  Map<String, dynamic> toRequest() => {
    ...raw,
    'items': [for (final l in lines) l.raw],
  };
}

/// One line of the bill. Figures stay the strings the server sent.
class BillLine {
  BillLine(Map<String, dynamic> raw) : raw = {...raw};

  factory BillLine.empty() => BillLine({'qty': '1', 'rate': '', 'discount_pct': '0'});

  final Map<String, dynamic> raw;

  String get name => raw.str('name');

  /// The name on the PDF, which can differ from the product it is saved under.
  String get billName => raw.str('bill_name');

  /// Loading, freight and the like: booked to the expense [ledger] instead of a product (web T-273).
  bool get isCharge => raw.boolOf('charge');

  /// Empty = the server picks the one that fits.
  String get ledger => raw.str('ledger');
  String get qty => raw.str('qty');
  String get rate => raw.str('rate');
  String get discount => raw.str('discount_pct', '0');
  String? get gstRate => raw.strOrNull('gst_rate');
  String get hsn => raw.str('hsn_sac');
  int? get unitId => raw.intOrNull('unit_id');

  BillLine copyWith(Map<String, dynamic> changes) => BillLine({...raw, ...changes});
}

/// The server's sums for the draft and what to look at before saving. [problems] stop the save, [warnings] do not.
class BillCheck {
  const BillCheck(this.raw);
  final Map<String, dynamic> raw;

  List<Map<String, dynamic>> get lines => raw.listOfMaps('lines');
  Map<String, dynamic> get totals => raw.mapOrNull('totals') ?? const {};
  bool? get matches => raw['matches'] as bool?;
  int? get supplierId => raw.intOrNull('supplier_id');

  /// The purchase this bill is already saved as.
  int? get voucherId => raw.intOrNull('voucher_id');
  List<String> get problems => _texts('problems');
  List<String> get warnings => _texts('warnings');

  List<String> _texts(String key) => [for (final t in (raw[key] as List?) ?? const []) '$t'];
}

class PurchaseBillRepository {
  PurchaseBillRepository(this._api, this._scope);
  final ApiClient _api;
  final CompanyScope _scope;

  String _path([String rest = '']) => _scope.path('/purchases/from-pdf$rest');

  Future<BillDraft> read(File pdf) async => BillDraft(await _api.upload(_path(), 'file', pdf));

  Future<BillCheck> check(BillDraft draft) async {
    final body = (await _api.post(_path('/check'), data: draft.toRequest()) as Map).cast<String, dynamic>();
    return BillCheck(body.mapOrNull('meta')?.mapOrNull('check') ?? const {});
  }

  /// Saving the same draft twice gives the same purchase (`client_uuid`).
  Future<Voucher> save(BillDraft draft) async =>
      Voucher.fromJson(await _api.postData(_path('/save'), data: draft.toRequest()), VoucherType.purchase);
}

final purchaseBillRepositoryProvider = Provider(
  (ref) => PurchaseBillRepository(ref.watch(apiClientProvider), ref.watch(companyScopeProvider)),
);
