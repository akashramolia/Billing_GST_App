import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import '../../../core/network/paged.dart';

/// A subscriber (SaaS account) as the platform admin sees it.
class Subscriber {
  const Subscriber(this.raw);
  final Map<String, dynamic> raw;

  int get id => raw.intOf('id');
  String get name => raw.str('name');
  String get email => raw.str('email');
  String? get mobile => raw.strOrNull('mobile');
  String? get planName => raw.mapOrNull('plan')?.strOrNull('name') ?? raw.strOrNull('plan_name');
  String get status => raw.str('status', 'active');
  bool get isSuspended => status == 'suspended';
  int get companiesCount => raw.intOf('companies_count');
  int get usersCount => raw.intOf('users_count');
  DateTime? get createdAt => raw.dateOrNull('created_at');
  DateTime? get deletionRequestedAt => raw.dateOrNull('deletion_requested_at');
  List<Map<String, dynamic>> get users => raw.listOfMaps('users');
  List<Map<String, dynamic>> get companies => raw.listOfMaps('companies');

  /// Group admin who owns this subscriber (null = created by the super admin / self sign-up).
  String? get adminName => raw.mapOrNull('admin')?.strOrNull('name');
  int? get vouchersCount => raw.intOrNull('vouchers_count') ?? raw.intOrNull('vouchers');
}

/// A group admin (super admin only manages these).
class GroupAdmin {
  const GroupAdmin(this.raw);
  final Map<String, dynamic> raw;
  int get id => raw.intOf('id');
  String get name => raw.str('name');
  String get email => raw.str('email');
  String? get mobile => raw.strOrNull('mobile');
  bool get isActive => raw.containsKey('is_active') ? raw.boolOf('is_active') : true;
  int get accountsCount => raw.intOf('accounts_count');
  DateTime? get createdAt => raw.dateOrNull('created_at');
}

class Plan {
  const Plan(this.raw);
  final Map<String, dynamic> raw;
  int get id => raw.intOf('id');
  String get name => raw.str('name');
  String? get price => raw.strOrNull('price');
  String? get code => raw.strOrNull('code');
  String get interval => raw.str('interval', 'month');
  bool get isActive => raw.containsKey('is_active') ? raw.boolOf('is_active') : true;
  bool get isDefault => raw.boolOf('is_default');
  int? get accountsCount => raw.intOrNull('accounts_count');
  Map<String, dynamic> get limits => raw.mapOrNull('limits') ?? const {};
}

/// A released app version; admin can mark it "update required" (APP-UPD-03).
class AppVersionRow {
  const AppVersionRow(this.raw);
  final Map<String, dynamic> raw;
  int get id => raw.intOf('id');
  String get platform => raw.str('platform', 'android');
  String get version => raw.str('version');
  bool get updateRequired => raw.boolOf('update_required');
  bool get isLatest => raw.boolOf('is_latest');
  String? get storeUrl => raw.strOrNull('store_url');
  String? get message => raw.strOrNull('message');
  DateTime? get createdAt => raw.dateOrNull('created_at');
}

/// `/admin/*` endpoints (platform admin only; 403 for others).
class AdminRepository {
  AdminRepository(this._api);
  final ApiClient _api;

  Future<List<Map<String, dynamic>>> stats() async {
    final body = await _api.getData('/admin/stats');
    final tiles = body['tiles'];
    if (tiles is List) return tiles.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
    // Plain map of numbers → tiles.
    return [
      for (final e in body.entries)
        if (e.value is! Map && e.value is! List) {'key': e.key, 'label': e.key.replaceAll('_', ' '), 'value': e.value},
    ];
  }

  /// [bearer]: the parked admin token, when switching subscriber while impersonating.
  Future<Paged<Subscriber>> accounts(ListQuery q, {String? bearer}) async {
    final body = await _api.get('/admin/accounts', query: q.toParams(), bearer: bearer);
    return Paged.fromJson(body is Map ? body.cast<String, dynamic>() : {'data': body}, Subscriber.new);
  }

  Future<Subscriber> account(int id) async => Subscriber(await _api.getData('/admin/accounts/$id'));

  Future<Subscriber> createAccount(Map<String, dynamic> body) async =>
      Subscriber(await _api.postData('/admin/accounts', data: body));

  Future<void> suspend(int id, String? reason) =>
      _api.post('/admin/accounts/$id/suspend', data: {if (reason != null && reason.isNotEmpty) 'reason': reason});

  Future<void> reactivate(int id) => _api.post('/admin/accounts/$id/reactivate');

  /// Locked months of a subscriber's companies: id, company_name, month, label, locked_by, locked_at (APP-ADM-09).
  Future<List<Map<String, dynamic>>> monthLocks(int accountId) =>
      _api.getList('/admin/accounts/$accountId/month-locks');

  Future<void> unlockMonth(int accountId, int lockId) => _api.delete('/admin/accounts/$accountId/month-locks/$lockId');

  Future<List<Plan>> plans() async => (await _api.getList('/admin/plans')).map(Plan.new).toList();

  Future<Paged<GroupAdmin>> admins(ListQuery q) async {
    final body = await _api.get('/admin/admins', query: q.toParams());
    return Paged.fromJson(body is Map ? body.cast<String, dynamic>() : {'data': body}, GroupAdmin.new);
  }

  Future<GroupAdmin> saveAdmin(int? id, Map<String, dynamic> body) async => GroupAdmin(
    id == null ? await _api.postData('/admin/admins', data: body) : await _api.putData('/admin/admins/$id', data: body),
  );

  /// Super admin: move a subscriber to a group admin (null = back to the super admin).
  Future<void> assignAdmin(int accountId, int? adminId) =>
      _api.putData('/admin/accounts/$accountId/admin', data: {'admin_id': adminId});

  Future<List<AppVersionRow>> appVersions() async =>
      (await _api.getList('/admin/app-versions')).map(AppVersionRow.new).toList();

  Future<void> saveAppVersion(int? id, Map<String, dynamic> body) async => id == null
      ? await _api.postData('/admin/app-versions', data: body)
      : await _api.putData('/admin/app-versions/$id', data: body);

  Future<void> deleteAppVersion(int id) => _api.delete('/admin/app-versions/$id');

  Future<Plan> savePlan(int? id, Map<String, dynamic> body) async => Plan(
    id == null ? await _api.postData('/admin/plans', data: body) : await _api.putData('/admin/plans/$id', data: body),
  );
}

final adminRepositoryProvider = Provider<AdminRepository>((ref) => AdminRepository(ref.watch(apiClientProvider)));

final adminStatsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) => ref.watch(adminRepositoryProvider).stats(),
);

final adminPlansProvider = FutureProvider.autoDispose<List<Plan>>((ref) => ref.watch(adminRepositoryProvider).plans());

final subscriberProvider = FutureProvider.autoDispose.family<Subscriber, int>(
  (ref, id) => ref.watch(adminRepositoryProvider).account(id),
);

final subscriberMonthLocksProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, int>(
  (ref, id) => ref.watch(adminRepositoryProvider).monthLocks(id),
);

final appVersionsProvider = FutureProvider.autoDispose<List<AppVersionRow>>(
  (ref) => ref.watch(adminRepositoryProvider).appVersions(),
);

/// Active group admins for pickers (super admin only).
final groupAdminsProvider = FutureProvider.autoDispose<List<GroupAdmin>>((ref) async {
  final page = await ref.watch(adminRepositoryProvider).admins(const ListQuery(perPage: 100));
  return page.items.where((a) => a.isActive).toList();
});
