import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/features/dashboard/dashboard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Akash 21 Dec: Total purchase matches the Purchase Register, with debit notes on a second line.
void main() {
  testWidgets('Total purchase shows the register total and the debit-note line without overflowing', (t) async {
    t.view.physicalSize = const Size(360 * 3, 1400 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.build(AppThemeKey.aristo),
          home: const Scaffold(
            body: DashboardBody(
              data: {
                'tiles': [
                  {'key': 'today_sales', 'label': "Today's Sales", 'value': '0.00'},
                  {
                    'key': 'total_purchase',
                    'label': 'Total Purchase (FY)',
                    'value': '168000.00',
                    'sub': 'Debit notes ₹ 10,500.00 · net ₹ 1,57,500.00',
                  },
                ],
                'charts': {'monthly_sales': [], 'monthly_gst': []},
                'low_stock': [],
              },
            ),
          ),
        ),
      ),
    );
    await t.pump();
    expect(find.text('₹ 1,68,000.00'), findsOneWidget);
    expect(find.text('Debit notes ₹ 10,500.00 · net ₹ 1,57,500.00'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
