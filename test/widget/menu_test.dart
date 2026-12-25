import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/core/auth/access.dart';
import 'package:aristo_billing/features/home/menu_screen.dart';
import 'package:aristo_billing/features/home/menus.dart';
import 'package:aristo_billing/features/reports/data/report_catalog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// APP-MNU-03: the menu is Akash's list of 24 Dec, one heading open at a time.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> show(WidgetTester t, {Access access = Access.full}) async {
    t.view.physicalSize = const Size(360 * 3, 1600 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [accessProvider.overrideWithValue(access)],
        child: MaterialApp(theme: AppTheme.build(AppThemeKey.aristo), home: const MenuScreen()),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String title) async {
    await t.tap(find.text(title));
    await t.pumpAndSettle();
  }

  test('has the nine headings of the web menu, then the rest, and every report', () {
    expect(kMenu.map((h) => h.title), [
      'Masters',
      'Billing',
      'Accounting Voucher',
      'GST Expenses Voucher',
      'Reports',
      'Admin Report',
      'GST Utility',
      'Financial Report',
      'Tools & Utilities',
      'Other',
    ]);
    final onMenu = {
      for (final h in kMenu)
        for (final (_, n) in menuScreens(h.children, h.title))
          if (n.route!.startsWith('/reports/')) Uri.parse(n.route!).pathSegments.last,
    };
    expect(onMenu.where((k) => reportByKey(k) == null), isEmpty);
    // Older names of the outstanding and output reports, opened by the dashboard.
    expect({for (final r in kReports) r.key}.difference(onMenu), {'receivables', 'payables', 'gst-output'});
  });

  testWidgets('opening a heading closes the other, and a sub-heading its neighbour', (t) async {
    await show(t);
    expect(find.text('Clients'), findsNothing);
    await tap(t, 'Masters');
    expect(find.text('Clients'), findsOneWidget);

    await tap(t, 'Billing');
    expect(find.text('Clients'), findsNothing);
    await tap(t, 'Sales');
    expect(find.text('Sales Invoice'), findsOneWidget);
    await tap(t, 'Purchase');
    expect(find.text('Purchase Invoice'), findsOneWidget);
    expect(find.text('Sales Invoice'), findsNothing);

    // Closed with its heading, so it is closed when the heading opens again.
    await tap(t, 'Billing');
    await tap(t, 'Billing');
    expect(find.text('Purchase'), findsOneWidget);
    expect(find.text('Purchase Invoice'), findsNothing);
  });

  testWidgets('reaches the fourth level', (t) async {
    await show(t);
    await tap(t, 'Reports');
    await tap(t, 'Register');
    await tap(t, 'Sales Register');
    expect(find.text('GST Sales Register'), findsOneWidget);
    expect(find.text('Cashbook Register'), findsOneWidget);
    await tap(t, 'Purchase Register');
    expect(find.text('GST Sales Register'), findsNothing);
    expect(find.text('GST Purchase Register'), findsOneWidget);
  });

  testWidgets('search looks through every level and says where a screen is', (t) async {
    await show(t);
    await t.enterText(find.byType(TextField), 'supplier wise');
    await t.pumpAndSettle();
    expect(find.text('Supplier Wise'), findsOneWidget);
    expect(find.text('Admin Report › Purchase Report'), findsOneWidget);
    expect(find.text('Masters'), findsNothing);
  });

  testWidgets('leaves out what the account does not have', (t) async {
    await show(t, access: const Access(isOwner: true, hidden: {'e_invoice'}));
    await tap(t, 'Billing');
    expect(find.text('E-Way Bill'), findsOneWidget);
    expect(find.text('E-Invoice'), findsNothing);
    await tap(t, 'Tools & Utilities');
    expect(find.text('E-Way Bill Login User Credential'), findsOneWidget);
    expect(find.text('E-Invoice Login User Credential'), findsNothing);
  });
}
