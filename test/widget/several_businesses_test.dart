import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/core/auth/access.dart';
import 'package:aristo_billing/core/auth/session.dart';
import 'package:aristo_billing/core/context/app_context.dart';
import 'package:aristo_billing/features/auth/data/user.dart';
import 'package:aristo_billing/features/company/data/company.dart';
import 'package:aristo_billing/features/company/data/company_repository.dart';
import 'package:aristo_billing/features/company/presentation/company_screens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Session extends SessionController {
  @override
  Future<AppUser?> build() async => AppUser.fromJson(const {
    'id': 2,
    'name': 'Meena',
    'email': 'm@example.com',
    'account': {'id': 3, 'business_name': 'Meena Stores'},
    'is_owner': true,
    'permissions': <String, dynamic>{},
  });
}

class _Companies implements CompanyRepository {
  @override
  Future<List<Company>> list() async => [
    Company.fromJson(const {
      'id': 7,
      'name': 'Own Shop',
      'business_name': 'Meena Stores',
      'access': {'is_owner': true, 'role': null, 'permissions': <String, dynamic>{}, 'unavailable': <dynamic>[]},
    }),
    Company.fromJson(const {
      'id': 8,
      'name': 'ABC Traders',
      'business_name': 'Rajesh Group',
      'access': {
        'is_owner': false,
        'role': {'id': 5, 'name': 'Billing operator'},
        'permissions': {
          'sales': ['view', 'create'],
        },
        'unavailable': <dynamic>[],
      },
    }),
  ];
  @override
  Future<List<FinancialYear>> financialYears(int companyId) async => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// APP-USR-05: one login with companies of several subscribers.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> show(WidgetTester t, Widget home) async {
    t.view.physicalSize = const Size(360 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final c = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(_Session.new),
        companyRepositoryProvider.overrideWithValue(_Companies()),
      ],
    );
    addTearDown(c.dispose);
    await c.read(sessionProvider.future);
    c.listen(appContextProvider, (_, _) {});
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: AppTheme.build(AppThemeKey.aristo), home: home),
      ),
    );
    await t.pumpAndSettle();
    return c;
  }

  testWidgets('the list after login names each business, and the role follows the chosen company', (t) async {
    final c = await show(t, const SelectCompanyScreen());
    expect(find.text('Meena Stores'), findsOneWidget);
    expect(find.text('Rajesh Group'), findsOneWidget);

    await t.tap(find.text('ABC Traders'));
    await t.pumpAndSettle();
    expect(c.read(accessProvider).isOwner, isFalse);
    expect(c.read(accessProvider).roleName, 'Billing operator');
    expect(c.read(accessProvider).canOpen('/settings/users'), isFalse);
    // A new company goes to their own account, so it stays possible.
    expect(c.read(mayCreateCompanyProvider), isTrue);

    final own = c.read(appContextProvider).value!.companies.first;
    await c.read(appContextProvider.notifier).selectCompany(own);
    expect(c.read(accessProvider).isOwner, isTrue);
  });

  testWidgets('only the own company can be edited', (t) async {
    await show(t, const CompanyListScreen());
    await t.tap(find.byType(PopupMenuButton<String>).last);
    await t.pumpAndSettle();
    expect(find.text('Switch to this company'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
  });
}
