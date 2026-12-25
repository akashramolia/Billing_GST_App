import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/company/data/company.dart';
import '../../features/company/data/company_repository.dart';
import '../auth/session.dart';
import '../network/api_client.dart';

class AppContextState {
  const AppContextState({this.company, this.fy, this.years = const [], this.companies = const []});
  final Company? company;
  final FinancialYear? fy;
  final List<FinancialYear> years;
  final List<Company> companies;

  bool get ready => company != null && fy != null;
}

/// Active company + financial year. Every company-scoped provider watches
/// [companyScopeProvider], so switching rebuilds (and clears) their data.
class AppContextController extends AsyncNotifier<AppContextState> {
  static const _kCompany = 'active_company_id';
  static const _kFy = 'active_fy_id';

  @override
  Future<AppContextState> build() async {
    // The owner may have taken this company away from the user (web T-276): load their companies again.
    ref.watch(roleChangedSignalProvider);
    final user = await ref.watch(sessionProvider.future);
    if (user == null) return const AppContextState();
    // Platform admin in the admin area has no companies of their own.
    if (user.isPlatformAdmin && !user.isImpersonated) return const AppContextState();
    final repo = ref.read(companyRepositoryProvider);
    final companies = await repo.list();
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getInt(_kCompany);
    Company? company;
    for (final c in companies) {
      if (c.id == savedId) company = c;
    }
    if (company == null && companies.length == 1) company = companies.first;
    if (company == null) return AppContextState(companies: companies);
    return _withCompany(company, companies, preferredFyId: prefs.getInt(_kFy));
  }

  Future<AppContextState> _withCompany(Company company, List<Company> companies, {int? preferredFyId}) async {
    final years = await ref.read(companyRepositoryProvider).financialYears(company.id);
    FinancialYear? fy;
    for (final y in years) {
      if (y.id == preferredFyId) fy = y;
    }
    fy ??= years.where((y) => y.isCurrent).firstOrNull;
    fy ??= years.where((y) => y.contains(DateTime.now())).firstOrNull;
    fy ??= years.firstOrNull;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kCompany, company.id);
    if (fy != null) await prefs.setInt(_kFy, fy.id);
    return AppContextState(company: company, fy: fy, years: years, companies: companies);
  }

  Future<void> selectCompany(Company company) async {
    final companies = state.value?.companies ?? [company];
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _withCompany(company, companies));
  }

  Future<void> selectFy(FinancialYear fy) async {
    final current = state.value;
    if (current == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kFy, fy.id);
    state = AsyncData(
      AppContextState(company: current.company, fy: fy, years: current.years, companies: current.companies),
    );
  }

  /// Reload companies and years (after create/edit), keeping the selection.
  Future<void> reload({int? selectCompanyId}) async {
    final prefs = await SharedPreferences.getInstance();
    if (selectCompanyId != null) {
      await prefs.setInt(_kCompany, selectCompanyId);
      await prefs.remove(_kFy);
    }
    ref.invalidateSelf();
    await future;
  }

  static Future<void> clearSaved() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kCompany);
    await prefs.remove(_kFy);
  }
}

final appContextProvider = AsyncNotifierProvider<AppContextController, AppContextState>(AppContextController.new);

/// The open company, for the few API calls outside `/companies/{id}` that depend on it.
final openCompanyIdProvider = Provider<int?>((ref) => ref.watch(appContextProvider).value?.company?.id);

/// Scope for company-scoped API calls.
class CompanyScope {
  const CompanyScope({required this.company, required this.fy});
  final Company company;
  final FinancialYear fy;

  /// `/companies/{id}`
  String get base => '/companies/${company.id}';
  String path(String p) => '$base$p';
  Map<String, dynamic> get fyParam => {'fy': fy.label};

  @override
  bool operator ==(Object other) => other is CompanyScope && other.company.id == company.id && other.fy.id == fy.id;

  @override
  int get hashCode => Object.hash(company.id, fy.id);
}

final companyScopeProvider = Provider<CompanyScope>((ref) {
  final ctx = ref.watch(appContextProvider).value;
  final company = ctx?.company;
  final fy = ctx?.fy;
  if (company == null || fy == null) {
    throw StateError('No active company / financial year');
  }
  return CompanyScope(company: company, fy: fy);
});
