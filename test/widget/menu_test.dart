import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/features/home/menus.dart';
import 'package:aristo_billing/features/reports/data/report_catalog.dart';
import 'package:aristo_billing/features/reports/presentation/report_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// APP-MNU-01: the menu follows Akash's nine headings (24 Dec).
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> show(WidgetTester t, Widget home) async {
    t.view.physicalSize = const Size(360 * 3, 4000 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: AppTheme.build(AppThemeKey.aristo), home: home),
      ),
    );
    await t.pumpAndSettle();
  }

  test('every report on the menu exists', () {
    for (final s in kReportMenu) {
      for (final k in s.keys) {
        expect(reportByKey(k), isNotNull, reason: k);
      }
    }
  });

  testWidgets('billing tab lists the documents in order', (t) async {
    await show(t, const MenuScreen(title: 'Billing', sections: vouchersMenu));
    expect(find.text('Credit note with stock'), findsOneWidget);
    expect(find.text('Credit note without stock'), findsOneWidget);
    expect(t.getTopLeft(find.text('Sales')).dy, lessThan(t.getTopLeft(find.text('Accounting voucher')).dy));
  });

  testWidgets('reports tab shows the four headings and search narrows them', (t) async {
    await show(t, const ReportsMenuScreen());
    for (final h in ['Admin report', 'GST utility', 'Financial report']) {
      expect(find.text(h), findsOneWidget);
    }
    await t.enterText(find.byType(TextField), 'supplier');
    await t.pumpAndSettle();
    expect(find.text('Supplier-wise purchase'), findsOneWidget);
    expect(find.text('Financial report'), findsNothing);
  });

  testWidgets('a section closes on a tap, stays closed, and opens again; Cash and Bank book are in Billing', (t) async {
    await show(t, const MenuScreen(title: 'Billing', sections: vouchersMenu));
    expect(find.text('Cash book'), findsOneWidget);
    expect(find.text('Bank book'), findsOneWidget);
    await t.tap(find.text('Accounting voucher'));
    await t.pumpAndSettle();
    expect(find.text('Bank book'), findsNothing);
    expect(find.text('Sales invoice'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getStringList('folded_menu'), ['Billing/Accounting voucher']);
    await t.tap(find.text('Accounting voucher'));
    await t.pumpAndSettle();
    expect(find.text('Bank book'), findsOneWidget);
  });
}
