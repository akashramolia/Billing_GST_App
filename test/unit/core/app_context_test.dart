import 'package:aristo_billing/core/auth/session.dart';
import 'package:aristo_billing/core/context/app_context.dart';
import 'package:aristo_billing/core/network/api_client.dart';
import 'package:aristo_billing/features/auth/data/user.dart';
import 'package:aristo_billing/features/company/data/company.dart';
import 'package:aristo_billing/features/company/data/company_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Session extends SessionController {
  @override
  Future<AppUser?> build() async => AppUser.fromJson(const {'id': 2, 'name': 'Meena', 'email': 'm@example.com'});
}

class _Companies implements CompanyRepository {
  List<Company> assigned = const [Company(id: 7, name: 'ABC Traders'), Company(id: 8, name: 'Second Traders')];

  @override
  Future<List<Company>> list() async => assigned;
  @override
  Future<List<FinancialYear>> financialYears(int companyId) async => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// APP-USR-04: the owner takes the open company away from the user.
void main() {
  test('leaves a company that is no longer assigned', () async {
    SharedPreferences.setMockInitialValues({'active_company_id': 7});
    final repo = _Companies();
    final c = ProviderContainer(
      overrides: [sessionProvider.overrideWith(_Session.new), companyRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);
    c.listen(appContextProvider, (_, _) {});
    expect((await c.read(appContextProvider.future)).company?.id, 7);

    repo.assigned = [repo.assigned.last];
    c.read(roleChangedSignalProvider.notifier).fire();
    expect((await c.read(appContextProvider.future)).company?.id, 8);

    repo.assigned = const [];
    c.read(roleChangedSignalProvider.notifier).fire();
    expect((await c.read(appContextProvider.future)).company, isNull);
  });
}
