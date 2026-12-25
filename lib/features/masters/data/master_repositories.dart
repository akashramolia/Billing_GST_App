import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/context/app_context.dart';
import '../../../core/data/crud_repository.dart';
import '../../../core/lookups/lookups.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import 'models.dart';

CrudRepository<T> _repo<T>(Ref ref, String resource, T Function(Map<String, dynamic>) fromJson) =>
    CrudRepository<T>(ref.watch(apiClientProvider), ref.watch(companyScopeProvider), resource, fromJson);

final groupRepositoryProvider = Provider((ref) => _repo(ref, 'groups', AccountGroup.fromJson));
final ledgerRepositoryProvider = Provider((ref) => _repo(ref, 'ledgers', Ledger.fromJson));
final clientRepositoryProvider = Provider((ref) => _repo(ref, 'clients', Ledger.fromJson));
final supplierRepositoryProvider = Provider((ref) => _repo(ref, 'suppliers', Ledger.fromJson));
final productRepositoryProvider = Provider((ref) => _repo(ref, 'products', Product.fromJson));
final categoryRepositoryProvider = Provider((ref) => _repo(ref, 'categories', Category.fromJson));
final unitRepositoryProvider = Provider((ref) => _repo(ref, 'units', Unit.fromJson));

/// All groups as a tree (cached per company).
final groupTreeProvider = FutureProvider<List<AccountGroup>>((ref) async {
  final repo = ref.watch(groupRepositoryProvider);
  final body = await repo.api.get(repo.basePath, query: {'tree': 1, 'per_page': 500});
  final list = unwrapList(body).map(AccountGroup.fromJson).toList();
  return AccountGroup.buildTree(list);
});

final categoriesProvider = FutureProvider<List<Category>>((ref) => ref.watch(categoryRepositoryProvider).all());

/// Company units, falling back to the global list.
final unitsProvider = FutureProvider<List<Unit>>((ref) async {
  try {
    final list = await ref.watch(unitRepositoryProvider).all();
    if (list.isNotEmpty) return list;
  } catch (_) {}
  return (await ref.watch(apiClientProvider).getList('/units')).map(Unit.fromJson).toList();
});

/// Cash and bank ledgers for receipts/payments.
final cashBankLedgersProvider = FutureProvider<List<Ledger>>((ref) async {
  final repo = ref.watch(ledgerRepositoryProvider);
  final lists = await Future.wait([
    repo.all(filters: {'group_key': 'cash_in_hand'}),
    repo.all(filters: {'group_key': 'bank_accounts'}),
  ]);
  return [...lists[0], ...lists[1]];
});

/// Bank accounts only (Bank Book filter).
final bankLedgersProvider = FutureProvider<List<Ledger>>(
  (ref) => ref.watch(ledgerRepositoryProvider).all(filters: {'group_key': 'bank_accounts'}),
);

/// Sales / purchase ledgers for item vouchers.
final salesLedgersProvider = FutureProvider<List<Ledger>>(
  (ref) => ref.watch(ledgerRepositoryProvider).all(filters: {'group_key': 'sales'}),
);
final purchaseLedgersProvider = FutureProvider<List<Ledger>>(
  (ref) => ref.watch(ledgerRepositoryProvider).all(filters: {'group_key': 'purchase'}),
);

/// The ledgers whose group is of [nature]; the ledger itself only knows its group.
List<Ledger> ledgersOfNature(List<Ledger> ledgers, List<AccountGroup> tree, GroupNature nature) {
  final groups = {
    for (final (g, _) in AccountGroup.flatten(tree))
      if (g.nature == nature) g.id,
  };
  return ledgers.where((l) => groups.contains(l.groupId)).toList();
}

/// Active ledgers a GST expense can be booked to. Read again each time the picker opens on a new form.
final expenseLedgersProvider = FutureProvider.autoDispose<List<Ledger>>(
  (ref) async => ledgersOfNature(
    await ref.watch(ledgerRepositoryProvider).all(filters: {'active': 1}),
    await ref.watch(groupTreeProvider.future),
    GroupNature.expenses,
  ),
);

/// Salesmen, for sales bills, challans and proformas (web T-239).
final salesmanRepositoryProvider = Provider((ref) => _repo(ref, 'salesmen', Salesman.fromJson));
final salesmenProvider = FutureProvider<List<Salesman>>((ref) => ref.watch(salesmanRepositoryProvider).all());

/// GST tax masters of the company (web T-246).
final gstRateRepositoryProvider = Provider((ref) => _repo(ref, 'gst-rates', GstTaxRate.fromJson));
final gstTaxRatesProvider = FutureProvider<List<GstTaxRate>>((ref) => ref.watch(gstRateRepositoryProvider).all());

/// Ledger statement / history and outstanding bills.
class LedgerExtras {
  LedgerExtras(this._api, this._scope);
  final ApiClient _api;
  final CompanyScope _scope;

  Future<Map<String, dynamic>> statement(int ledgerId, {String? from, String? to, int page = 1}) async {
    final body = await _api.get(
      _scope.path('/ledgers/$ledgerId/statement'),
      query: {'from': from, 'to': to, 'fy': _scope.fy.label, 'page': page, 'per_page': 50},
    );
    return body is Map ? body.cast<String, dynamic>() : {'data': body};
  }

  /// Current balance (`GET /ledgers/{id}/balance`), up to [asOf] when given.
  Future<DrCr> balance(int ledgerId, {String? asOf}) async {
    final data = await _api.getData(_scope.path('/ledgers/$ledgerId/balance'), query: {'as_of': asOf});
    return DrCr.fromJson(data, 'balance', 'balance_type');
  }

  Future<List<Map<String, dynamic>>> outstandingBills(int ledgerId) =>
      _api.getList(_scope.path('/ledgers/$ledgerId/outstanding-bills'));

  Future<Map<String, dynamic>> partyHistory(String resource, int id, {int page = 1}) async {
    final body = await _api.get(_scope.path('/$resource/$id/history'), query: {'page': page, 'fy': _scope.fy.label});
    return body is Map ? body.cast<String, dynamic>() : {'data': body};
  }

  Future<Map<String, dynamic>> partyOutstanding(String resource, int id) async {
    final body = await _api.get(_scope.path('/$resource/$id/outstanding'));
    return body is Map ? body.cast<String, dynamic>() : {'data': body};
  }

  Future<Map<String, dynamic>> productStockLedger(int productId, {int page = 1}) async {
    final body = await _api.get(
      _scope.path('/products/$productId/stock-ledger'),
      query: {'page': page, 'fy': _scope.fy.label},
    );
    return body is Map ? body.cast<String, dynamic>() : {'data': body};
  }
}

final ledgerExtrasProvider = Provider(
  (ref) => LedgerExtras(ref.watch(apiClientProvider), ref.watch(companyScopeProvider)),
);

/// Balance shown under a ledger field once a ledger is picked (Akash, 17 Dec).
final ledgerBalanceProvider = FutureProvider.autoDispose.family<DrCr, int>(
  (ref, ledgerId) => ref.watch(ledgerExtrasProvider).balance(ledgerId),
);
