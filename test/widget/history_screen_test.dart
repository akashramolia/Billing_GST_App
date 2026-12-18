import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/core/context/app_context.dart';
import 'package:aristo_billing/features/company/data/company.dart';
import 'package:aristo_billing/features/history/data/history_entry.dart';
import 'package:aristo_billing/features/history/presentation/history_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// APP-HIS-01: the History page says who did what, when, and each field's old → new value.
void main() {
  final edited = {
    'event': 'updated',
    'event_label': 'Edited',
    'user': 'Akash',
    'at': '2026-12-18T10:30:00+05:30',
    'summary': 'Date, Line 1 changed',
    'changes': [
      {'field': 'date', 'label': 'Date', 'from': '12-12-2026', 'to': '13-12-2026'},
      {'field': 'items.0', 'label': 'Line 1', 'from': 'Cement: 2 × ₹350.00', 'to': 'Cement: 3 × ₹350.00'},
      {'field': 'items.1', 'label': 'Line 2 added', 'from': null, 'to': 'Sand: 1 × ₹50.00'},
    ],
  };

  test('parses new and old server formats', () {
    final e = HistoryEntry.fromJson(edited);
    expect(e.label, 'Edited');
    expect(e.user, 'Akash');
    expect(e.changes, hasLength(3));
    expect(e.changes[2].from, isNull);

    // Before T-142 the server sent only event/user/at.
    final old = HistoryEntry.fromJson({'event': 'cancelled', 'user': 'Ravi', 'at': '2026-12-17T09:00:00Z'});
    expect(old.label, 'Cancelled');
    expect(old.changes, isEmpty);
  });

  testWidgets('lists changes with user and old/new values', (t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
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
          historyProvider.overrideWith(
            (ref, path) async => [
              HistoryEntry.fromJson(edited),
              HistoryEntry.fromJson({'event': 'created', 'user': 'Akash', 'at': '2026-12-12T09:00:00+05:30'}),
            ],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.build(AppThemeKey.aristo),
          home: const HistoryScreen(title: 'Sales INV/26-27/0001', path: '/vouchers/1/history'),
        ),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Edited'), findsOneWidget);
    expect(find.text('Created'), findsOneWidget);
    expect(find.textContaining('by Akash'), findsNWidgets(2));
    expect(find.text('12-12-2026'), findsOneWidget);
    expect(find.text('13-12-2026'), findsOneWidget);
    expect(find.text('Line 2 added'), findsOneWidget);
    expect(find.text('3 CHANGES'), findsOneWidget);
  });
}
