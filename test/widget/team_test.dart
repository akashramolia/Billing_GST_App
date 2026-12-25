import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/core/auth/access.dart';
import 'package:aristo_billing/features/company/data/company.dart';
import 'package:aristo_billing/features/company/data/company_repository.dart';
import 'package:aristo_billing/features/home/menus.dart';
import 'package:aristo_billing/features/reports/presentation/report_screen.dart';
import 'package:aristo_billing/features/team/data/team.dart';
import 'package:aristo_billing/features/team/presentation/roles_screen.dart';
import 'package:aristo_billing/features/team/presentation/users_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTeam implements TeamRepository {
  Map<String, dynamic>? savedUser;
  (int?, String, Map<String, Set<String>>)? savedRole;
  int? removed;

  @override
  Future<List<TeamUser>> users() async => const [
    TeamUser(id: 1, name: 'Rajesh', email: 'owner@example.com', isOwner: true),
    TeamUser(
      id: 2,
      name: 'Meena',
      email: 'meena@example.com',
      mobile: '9876543211',
      roleId: 5,
      roleName: 'Billing operator',
      companies: [(id: 7, name: 'ABC Traders')],
    ),
    TeamUser(
      id: 3,
      name: 'Kiran',
      email: 'kiran@example.com',
      roleId: 5,
      roleName: 'Billing operator',
      isActive: false,
    ),
  ];

  @override
  Future<TeamRoles> roles() async => (
    roles: const [
      TeamRole(
        id: 5,
        name: 'Billing operator',
        usersCount: 2,
        permissions: {
          'sales': {'view', 'create'},
        },
      ),
    ],
    areas: const [
      PermissionArea(
        key: 'sales',
        group: 'Billing',
        label: 'Sales invoices',
        actions: [('view', 'View'), ('create', 'Add'), ('edit', 'Edit'), ('delete', 'Cancel & delete')],
      ),
      PermissionArea(key: 'import', group: 'Tools', label: 'Import data', actions: [('use', 'Allowed')]),
    ],
  );

  @override
  Future<void> saveUser(int? id, Map<String, dynamic> body) async => savedUser = {'id': id, ...body};
  @override
  Future<void> saveRole(int? id, String name, Map<String, Set<String>> permissions) async =>
      savedRole = (id, name, permissions);
  @override
  Future<void> removeUser(int id) async => removed = id;
  @override
  Future<void> sendPasswordLink(int id) async {}
  @override
  Future<void> deleteRole(int id) async {}
}

class _FakeCompanies implements CompanyRepository {
  List<Company> all = const [Company(id: 7, name: 'ABC Traders'), Company(id: 8, name: 'Second Traders')];

  @override
  Future<List<Company>> list() async => all;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// APP-USR-01..05: users, roles and menus of a role.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final team = _FakeTeam();

  Future<void> show(WidgetTester t, Widget home, {Access access = Access.full}) async {
    t.view.physicalSize = const Size(360 * 3, 1600 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          teamRepositoryProvider.overrideWithValue(team),
          companyRepositoryProvider.overrideWithValue(_FakeCompanies()),
          accessProvider.overrideWithValue(access),
        ],
        child: MaterialApp(theme: AppTheme.build(AppThemeKey.aristo), home: home),
      ),
    );
    await t.pumpAndSettle();
  }

  const operator = Access(
    isOwner: false,
    permissions: {
      'sales': {'view', 'create'},
      'stock_reports': {'view'},
    },
  );

  testWidgets('menus show only what the role opens', (t) async {
    await show(
      t,
      const MenuScreen(title: 'Billing', sections: vouchersMenu),
      access: operator,
    );
    expect(find.text('Sales invoice'), findsOneWidget);
    expect(find.text('Purchase invoice'), findsNothing);
    expect(find.text('Accounting voucher'), findsNothing);

    await show(
      t,
      const MenuScreen(title: 'Masters', sections: mastersMenu),
      access: operator,
    );
    expect(find.text('Clients'), findsNothing);
    expect(find.text('Companies'), findsOneWidget);
  });

  testWidgets('the reports tab shows only the allowed reports', (t) async {
    await show(t, const ReportsMenuScreen(), access: operator);
    expect(find.text('Financial report'), findsNothing);
    expect(find.textContaining('tock'), findsWidgets);
    expect(find.text('Trial balance'), findsNothing);
  });

  testWidgets('lists users and adds one', (t) async {
    await show(t, const UsersScreen());
    expect(find.text('Owner\nowner@example.com\nAll companies'), findsOneWidget);
    expect(find.text('Billing operator · Turned off\nkiran@example.com\nNo company'), findsOneWidget);
    // The owner has no menu.
    expect(find.byType(PopupMenuButton<String>), findsNWidgets(2));

    await t.tap(find.text('Add user'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextFormField, 'Name *'), 'Suresh');
    await t.enterText(find.widgetWithText(TextFormField, 'Email *'), 'suresh@example.com');
    expect(find.textContaining('Password'), findsNothing);
    await t.enterText(find.widgetWithText(TextFormField, 'Mobile number *'), '9876543210');
    await t.tap(find.byType(DropdownButtonFormField<TeamRole>));
    await t.pumpAndSettle();
    await t.tap(find.text('Billing operator').last);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Add user'));
    await t.pumpAndSettle();
    expect(find.text('Choose at least one company for this user.'), findsOneWidget);
    expect(team.savedUser, isNull);
    await t.tap(find.text('Select all'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Add user'));
    await t.pumpAndSettle();
    expect(team.savedUser, {
      'id': null,
      'name': 'Suresh',
      'mobile': '9876543210',
      'account_role_id': 5,
      'company_ids': [7, 8],
      'email': 'suresh@example.com',
    });
  });

  testWidgets('assigns another company to a user', (t) async {
    await show(t, const UsersScreen());
    await t.tap(find.text('Billing operator\nmeena@example.com\nABC Traders'));
    await t.pumpAndSettle();
    await t.tap(find.text('ABC Traders'));
    await t.tap(find.text('Second Traders'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await t.pumpAndSettle();
    expect(team.savedUser?['company_ids'], [8]);
  });

  testWidgets('removes a user after asking', (t) async {
    await show(t, const UsersScreen());
    await t.tap(find.byType(PopupMenuButton<String>).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Remove user'));
    await t.pumpAndSettle();
    await t.tap(find.text('Remove'));
    await t.pumpAndSettle();
    expect(team.removed, 2);
  });

  testWidgets('edits a role; other actions bring View along', (t) async {
    await show(t, const RolesScreen());
    expect(find.text('Sales invoices: View, Add'), findsOneWidget);
    await t.tap(find.text('Billing operator'));
    await t.pumpAndSettle();
    await t.tap(find.text('View'));
    await t.pumpAndSettle();
    await t.tap(find.text('Edit'));
    await t.tap(find.text('Allowed'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(team.savedRole?.$1, 5);
    expect(team.savedRole?.$3, {
      'sales': {'view', 'edit'},
      'import': {'use'},
    });
  });
}
