import 'package:aristo_billing/features/reports/presentation/ledger_pdf_layout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// APP-RPT-12: the ledger PDF can be printed in the Standard, Traditional or Memo style layout.
void main() {
  testWidgets('layout chips show the company default and pick a layout', (t) async {
    String? picked = 'unset';
    String? value;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (c, set) => LedgerLayoutChips(
              value: value,
              companyDefault: 'miracle',
              onChanged: (v) => set(() {
                value = v;
                picked = v;
              }),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Company default (Memo style)'), findsOneWidget);
    expect(find.text('Traditional'), findsOneWidget);
    // Neutral names only, no other software brand.
    expect(find.textContaining('Tally'), findsNothing);
    expect(find.textContaining('Miracle'), findsNothing);

    await t.tap(find.text('Traditional'));
    await t.pump();
    expect(picked, 'tally');
    expect(t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Traditional')).selected, isTrue);

    await t.tap(find.text('Company default (Memo style)'));
    await t.pump();
    expect(picked, isNull);
  });

  test('layout names', () {
    expect(ledgerPdfLayoutName('tally'), 'Traditional');
    expect(ledgerPdfLayoutName('miracle'), 'Memo style');
    expect(ledgerPdfLayoutName('unknown'), 'Standard');
  });
}
