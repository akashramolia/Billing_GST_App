import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/core/context/app_context.dart';
import 'package:aristo_billing/features/company/data/company.dart';
import 'package:aristo_billing/features/settings/data/company_settings.dart';
import 'package:aristo_billing/features/settings/data/month_lock.dart';
import 'package:aristo_billing/features/settings/presentation/month_lock_screen.dart';
import 'package:aristo_billing/features/vouchers/data/voucher.dart';
import 'package:aristo_billing/features/vouchers/data/voucher_repository.dart';
import 'package:aristo_billing/features/vouchers/presentation/voucher_detail_screen.dart';
import 'package:aristo_billing/features/vouchers/presentation/voucher_number_field.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Settings extends CompanySettingsController {
  @override
  Future<CompanySettings> build() async => const CompanySettings({});
}

class _Locks implements MonthLockRepository {
  _Locks({this.canUnlock = false});
  final bool canUnlock;
  final locked = {'2026-04'};
  final calls = <String>[];

  @override
  Future<MonthLocks> list() async => MonthLocks.fromJson({
    'data': [
      for (final (m, l) in [('2026-04', 'April 2026'), ('2026-05', 'May 2026')])
        {
          'month': m,
          'label': l,
          'is_locked': locked.contains(m),
          'locked_by': 'Ravi',
          'sales_count': 3,
          'vouchers_count': 5,
        },
    ],
    'meta': {'can_unlock': canUnlock, 'unlock_hint': 'Only the Aristo admin can unlock a month.'},
  });

  @override
  Future<void> lock(String month) async {
    calls.add('lock $month');
    locked.add(month);
  }

  @override
  Future<void> unlock(String month) async {
    calls.add('unlock $month');
    locked.remove(month);
  }
}

final _scope = CompanyScope(
  company: Company.fromJson({'id': 1, 'name': 'Test Co'}),
  fy: FinancialYear.fromJson({'id': 1, 'label': '2026-27', 'start_date': '2026-04-01', 'end_date': '2027-03-31'}),
);

/// APP-SET-07 month lock and APP-SAL-13 bill number.
void main() {
  Future<void> pump(WidgetTester t, Widget home, {_Locks? locks, Voucher? voucher}) async {
    t.view.physicalSize = const Size(412 * 3, 1600 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          companyScopeProvider.overrideWithValue(_scope),
          companySettingsProvider.overrideWith(_Settings.new),
          if (locks != null) monthLockRepositoryProvider.overrideWithValue(locks),
          if (voucher != null) voucherProvider.overrideWith((ref, k) async => voucher),
        ],
        child: MaterialApp(theme: AppTheme.build(AppThemeKey.aristo), home: home),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('the business can lock a month but gets no Unlock', (t) async {
    final repo = _Locks();
    await pump(t, const MonthLockScreen(), locks: repo);
    expect(find.text('LOCKED'), findsOneWidget);
    expect(find.text('Unlock'), findsNothing);
    expect(find.textContaining('Only the Aristo admin can unlock a month.'), findsOneWidget);

    await t.tap(find.widgetWithText(TextButton, 'Lock'));
    await t.pumpAndSettle();
    expect(find.text('Lock May 2026?'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Lock'));
    await t.pumpAndSettle();
    expect(repo.calls, ['lock 2026-05']);
    expect(find.text('LOCKED'), findsNWidgets(2));
    expect(find.textContaining('2 locked'), findsOneWidget);
  });

  testWidgets('an admin can unlock a month', (t) async {
    final repo = _Locks(canUnlock: true);
    await pump(t, const MonthLockScreen(), locks: repo);
    await t.tap(find.widgetWithText(TextButton, 'Unlock'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Unlock'));
    await t.pumpAndSettle();
    expect(repo.calls, ['unlock 2026-04']);
  });

  testWidgets('a bill in a locked month has no Edit, Cancel or Delete', (t) async {
    final v = Voucher.fromJson({
      'id': 5,
      'voucher_type': 'sales',
      'voucher_number': 'INV/1',
      'date': '2026-04-10',
      'month_locked': true,
      'grand_total': '118.00',
    }, VoucherType.sales);
    await pump(t, const VoucherDetailScreen(type: VoucherType.sales, id: 5), voucher: v);
    expect(find.textContaining('This month is locked'), findsOneWidget);
    expect(find.byTooltip('Edit'), findsNothing);
    expect(find.text('Share'), findsOneWidget);
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Cancel voucher'), findsNothing);
    expect(find.text('Delete voucher'), findsNothing);
  });

  testWidgets('the bill number is optional on a new bill and follows the GST rule', (t) async {
    final form = GlobalKey<FormState>();
    final c = TextEditingController();
    addTearDown(c.dispose);
    Future<void> field({required bool isEdit, String? original}) => t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: form,
            child: VoucherNumberField(controller: c, type: VoucherType.sales, isEdit: isEdit, original: original),
          ),
        ),
      ),
    );
    await field(isEdit: false);
    expect(form.currentState!.validate(), isTrue);
    c.text = 'INV 1';
    expect(form.currentState!.validate(), isFalse);
    c.text = 'INV/2026-27/000001';
    expect(form.currentState!.validate(), isFalse);
    c.text = 'INV/26-27/0009';
    expect(form.currentState!.validate(), isTrue);

    await field(isEdit: true, original: 'OLD NO/2026-27/00001');
    c.text = 'OLD NO/2026-27/00001';
    expect(form.currentState!.validate(), isTrue);
    c.text = '';
    expect(form.currentState!.validate(), isFalse);
  });

  test('the number is sent only when typed', () {
    final v = Voucher(type: VoucherType.sales, date: DateTime(2026, 5, 1));
    expect(v.toRequest(clientUuid: 'x').containsKey('voucher_number'), isFalse);
    v.typedNumber = ' INV/7 ';
    expect(v.toRequest(clientUuid: 'x')['voucher_number'], 'INV/7');
  });
}
