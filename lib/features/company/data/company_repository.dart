import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session.dart';
import '../../../core/network/api_client.dart';
import 'company.dart';

class CompanyRepository {
  CompanyRepository(this._api);
  final ApiClient _api;

  Future<List<Company>> list() async =>
      (await _api.getList('/companies', query: {'per_page': 100})).map(Company.fromJson).toList();

  Future<Company> get(int id) async => Company.fromJson(await _api.getData('/companies/$id'));

  Future<Company> create(Map<String, dynamic> body) async =>
      Company.fromJson(await _api.postData('/companies', data: body));

  Future<Company> update(int id, Map<String, dynamic> body) async =>
      Company.fromJson(await _api.putData('/companies/$id', data: body));

  Future<void> delete(int id) => _api.delete('/companies/$id');

  Future<void> uploadLogo(int id, File file) => _api.upload('/companies/$id/logo', 'logo', file);

  Future<List<FinancialYear>> financialYears(int companyId) async =>
      (await _api.getList('/companies/$companyId/financial-years')).map(FinancialYear.fromJson).toList()
        ..sort((a, b) => b.startDate.compareTo(a.startDate));

  Future<FinancialYear> createFinancialYear(int companyId, Map<String, dynamic> body) async =>
      FinancialYear.fromJson(await _api.postData('/companies/$companyId/financial-years', data: body));

  Future<void> setFyLock(int companyId, int fyId, bool lock) =>
      _api.post('/companies/$companyId/financial-years/$fyId/${lock ? 'lock' : 'unlock'}');
}

final companyRepositoryProvider = Provider<CompanyRepository>((ref) => CompanyRepository(ref.watch(apiClientProvider)));

/// Companies of the logged-in account. Rebuilt whenever the user changes (logout/login,
/// admin impersonation or switching subscriber), so another account's list is never shown.
final companiesProvider = FutureProvider<List<Company>>((ref) {
  ref.watch(sessionProvider.select((s) => (s.value?.id, s.value?.impersonatorName)));
  ref.watch(roleChangedSignalProvider);
  return ref.watch(companyRepositoryProvider).list();
});
