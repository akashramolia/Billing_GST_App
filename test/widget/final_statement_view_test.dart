import 'dart:convert';
import 'dart:io';

import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/features/reports/data/final_statement.dart';
import 'package:aristo_billing/features/reports/presentation/final_statement_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// APP-RPT-10: the Miracle P&L shows both sides, the capital transfer and opens a ledger on tap.
void main() {
  testWidgets('Miracle P&L renders and links ledgers', (t) async {
    t.view.physicalSize = const Size(412 * 3, 1600 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final st = FinalStatement.fromJson(
      jsonDecode(File('test/fixtures/statement_miracle_pl.json').readAsStringSync()) as Map<String, dynamic>,
    )!;
    int? opened;
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: AristoColors.blue)),
        home: Scaffold(
          body: SingleChildScrollView(
            child: FinalStatementView(statement: st, onLedger: (id, _) => opened = id),
          ),
        ),
      ),
    );
    // APP-RPT-11: neutral format name, no other software brand.
    expect(find.textContaining('Amount-first T-format'), findsOneWidget);
    expect(find.textContaining('Miracle'), findsNothing);
    expect(find.text('INCOME PARTICULARS'), findsOneWidget);
    expect(find.text('EXPENSE PARTICULARS'), findsOneWidget);
    expect(find.text('Transfer To Capital A/c'), findsOneWidget);
    expect(find.text('(Total Net Profit)'), findsOneWidget);
    expect(find.text('10,000.00'), findsWidgets);
    await t.tap(find.text('Shed Rent'));
    expect(opened, 22);
  });
}
