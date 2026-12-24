import 'dart:convert';
import 'dart:io';

import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/core/context/app_context.dart';
import 'package:aristo_billing/features/company/data/company.dart';
import 'package:aristo_billing/features/settings/data/company_settings.dart';
import 'package:aristo_billing/features/vouchers/data/voucher.dart';
import 'package:aristo_billing/features/vouchers/data/voucher_repository.dart';
import 'package:aristo_billing/features/vouchers/presentation/voucher_detail_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Settings extends CompanySettingsController {
  @override
  Future<CompanySettings> build() async => const CompanySettings({});
}

/// APP-UI-02: the receipt view names the party, the bills it settles and the Dr/Cr postings.
void main() {
  testWidgets('receipt view shows party, settled bills and postings', (t) async {
    t.view.physicalSize = const Size(412 * 3, 1600 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final j = jsonDecode(File('test/fixtures/receipt_detail.json').readAsStringSync()) as Map<String, dynamic>;
    final v = Voucher.fromJson(j, VoucherType.receipt);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          voucherProvider.overrideWith((ref, k) async => v),
          companySettingsProvider.overrideWith(_Settings.new),
          companyScopeProvider.overrideWithValue(
            CompanyScope(
              company: Company.fromJson({'id': 1, 'name': 'Test Co'}),
              fy: FinancialYear.fromJson({
                'id': 1,
                'label': '2026-27',
                'start_date': '2026-04-01',
                'end_date': '2027-03-31',
              }),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.build(AppThemeKey.aristo),
          home: VoucherDetailScreen(type: VoucherType.receipt, id: v.id!),
        ),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Received from'), findsOneWidget);
    expect(find.text('GREESHA ENGINEERING'), findsOneWidget);
    expect(find.text('Bill INV/26-27/0001'), findsOneWidget);
    expect(find.text('Advance'), findsOneWidget);
    expect(find.text('To GREESHA ENGINEERING'), findsOneWidget);
    expect(find.text('-'), findsNothing);

    // APP-HIS-01: no History tab; History is an item of the ⋮ menu.
    expect(find.byType(TabBar), findsNothing);
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    expect(find.text('History'), findsOneWidget);
  });
}
