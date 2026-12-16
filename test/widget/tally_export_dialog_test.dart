import 'package:aristo_billing/features/vouchers/presentation/tally_export_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<TallyExportRequest?> open(WidgetTester tester, DateTime from, DateTime to, {String? type}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    TallyExportRequest? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDialog<TallyExportRequest>(
              context: context,
              builder: (_) => TallyExportDialog(initialFrom: from, initialTo: to),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    if (type != null) await tester.enterText(find.byKey(const Key('tallyVoucherType')), type);
    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('defaults to voucher type Sales and returns the period', (tester) async {
    final r = await open(tester, DateTime(2026, 4, 1), DateTime(2027, 3, 31));
    expect(r, isNotNull);
    expect(r!.from, DateTime(2026, 4, 1));
    expect(r.to, DateTime(2027, 3, 31));
    expect(r.voucherType, 'Sales');
  });

  testWidgets('keeps a custom voucher type', (tester) async {
    final r = await open(tester, DateTime(2026, 12, 1), DateTime(2026, 12, 16), type: 'Sales Online');
    expect(r?.voucherType, 'Sales Online');
  });

  testWidgets('blocks To before From', (tester) async {
    final r = await open(tester, DateTime(2026, 12, 16), DateTime(2026, 12, 1));
    expect(r, isNull);
    expect(find.text('To date must be on or after the From date.'), findsOneWidget);
  });

  testWidgets('blocks a range longer than one financial year', (tester) async {
    final r = await open(tester, DateTime(2025, 4, 1), DateTime(2026, 12, 16));
    expect(r, isNull);
    expect(find.text('Pick at most one financial year at a time.'), findsOneWidget);
  });
}
