import 'package:aristo_billing/core/lookups/lookups.dart';
import 'package:aristo_billing/core/money/money.dart';
import 'package:aristo_billing/features/vouchers/data/voucher.dart';
import 'package:aristo_billing/features/vouchers/presentation/line_editor.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Akash 22 Dec: the line amount (before GST) can be typed, e.g. rounded, and the rate is worked back from it.
void main() {
  Future<VoucherItem? Function()> openEditor(WidgetTester t) async {
    t.view.physicalSize = const Size(412 * 3, 1600 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    VoucherItem? result;
    await t.pumpWidget(
      ProviderScope(
        overrides: [gstRatesProvider.overrideWith((ref) async => kDefaultGstRates)],
        child: MaterialApp(
          home: Builder(
            builder: (c) => Scaffold(
              body: TextButton(
                onPressed: () async => result = await showLineEditor(
                  c,
                  type: VoucherType.sales,
                  interState: false,
                  financial: false,
                  initial: VoucherItem(
                    productId: 1,
                    productName: 'Bolt',
                    qty: Decimal.fromInt(3),
                    rate: Decimal.fromInt(30),
                    gstRate: Decimal.fromInt(18),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    return () => result;
  }

  testWidgets('typing the amount works the rate back', (t) async {
    final result = await openEditor(t);
    expect(find.widgetWithText(TextFormField, '90.00'), findsOneWidget);

    await t.enterText(find.widgetWithText(TextFormField, '90.00'), '100');
    await t.pump();
    expect(find.widgetWithText(TextFormField, '33.3333'), findsOneWidget);

    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(formatRate(result()!.rate), '33.3333');
  });

  testWidgets('changing qty updates the amount', (t) async {
    await openEditor(t);
    await t.enterText(find.widgetWithText(TextFormField, '3'), '4');
    await t.pump();
    expect(find.widgetWithText(TextFormField, '120.00'), findsOneWidget);
  });
}
