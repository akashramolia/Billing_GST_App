import 'dart:io';

import 'package:aristo_billing/app/theme.dart';
import 'package:aristo_billing/core/auth/session.dart';
import 'package:aristo_billing/core/context/app_context.dart';
import 'package:aristo_billing/features/auth/data/user.dart';
import 'package:aristo_billing/features/bank/data/bank_statement.dart';
import 'package:aristo_billing/features/bank/presentation/import_statement_screen.dart';
import 'package:aristo_billing/features/company/data/company.dart';
import 'package:aristo_billing/features/reports/data/report_catalog.dart';
import 'package:aristo_billing/features/reports/data/report_repository.dart';
import 'package:aristo_billing/features/reports/presentation/report_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _line(int id, {String status = 'new', bool selected = true, String? ledger, bool ok = true}) => {
  'id': id,
  'date': '2026-04-0$id',
  'narration': 'UPI-RAVI PATEL-$id',
  'reference': '60911234567$id',
  'withdrawal': id.isOdd ? '750.00' : '0.00',
  'deposit': id.isOdd ? '0.00' : '88500.00',
  'balance': '1.00',
  'balance_ok': ok,
  'counter_ledger_id': ledger == null ? null : 7,
  'counter_ledger_name': ledger,
  'status': status,
  'selected': selected,
  'voucher_id': status == 'new' ? null : 40 + id,
  'voucher_type': status == 'new' ? null : 'payment',
  'voucher_number': status == 'new' ? null : 'PMT/26-27/000$id',
};

Map<String, dynamic> _statement(List<Map<String, dynamic>> lines, {bool locked = false}) => {
  'id': 5,
  'ledger_name': 'ICICI Savings A/c',
  'file_name': 'april.pdf',
  'status': locked ? 'locked' : 'review',
  'needs_password': locked,
  'from': locked ? null : '2026-04-01',
  'to': locked ? null : '2026-04-03',
  'opening': '5000.00',
  'closing': '60750.01',
  'account_mismatch': false,
  'lines': lines,
};

class _Repo implements BankStatementRepository {
  final calls = <String>[];

  @override
  Future<BankStatements> list() async => BankStatements.fromJson({
    'data': [
      {..._statement(const [], locked: true), 'lines_count': 0, 'saved_count': 0},
    ],
    'meta': {
      'accounts': [
        {'id': 9, 'name': 'ICICI Savings A/c'},
      ],
    },
  });

  @override
  Future<BankStatement> get(int id) async => BankStatement(_statement(const [], locked: true));

  @override
  Future<BankStatement> unlock(int id, String password) async {
    calls.add('unlock $password');
    if (password != 'rame1402') throw Exception('That password did not open the PDF.');
    return BankStatement(
      _statement([
        _line(1),
        _line(2, ledger: 'Nilkanth Stores', ok: false),
        _line(3, status: 'duplicate', selected: false),
      ]),
    );
  }

  @override
  Future<BankStatement> choose(int id, List<int> lines, bool save) async {
    calls.add('choose $lines $save');
    return BankStatement(_statement([_line(1, selected: save), _line(2, ledger: 'Nilkanth Stores')]));
  }

  @override
  Future<AssignResult> assign(int id, List<int> lines, int ledgerId) => throw UnimplementedError();

  @override
  Future<ImportResult> save(int id) async {
    calls.add('save');
    return (
      statement: BankStatement(
        _statement([_line(1, status: 'imported'), _line(2, status: 'imported', ledger: 'Nilkanth Stores')]),
      ),
      imported: 2,
      failed: 0,
      suspense: 1,
    );
  }

  @override
  Future<BankStatement> setLedger(int id, int line, int? ledgerId) => throw UnimplementedError();
  @override
  Future<BankStatement> upload(int ledgerId, File file) => throw UnimplementedError();
  @override
  Future<void> discard(int id) async => calls.add('discard');
}

class _Session extends SessionController {
  _Session(this.canImport);
  final bool canImport;
  @override
  Future<AppUser?> build() async =>
      AppUser.fromJson({'id': 1, 'name': 'A', 'email': 'a@b.c', 'can_import_bank_statements': canImport});
}

class _Reports implements ReportRepository {
  @override
  Future<ReportResult> run(ReportDef def, Map<String, Object?> params) async => const ReportResult(
    columns: [
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('account', 'Bank account'),
      ReportColumn('particulars', 'Particulars'),
      ReportColumn('debit', 'Deposit', ColType.money),
      ReportColumn('credit', 'Withdrawal', ColType.money),
    ],
    rows: [
      {
        'date': '2026-04-01',
        'account': 'HDFC Current A/c',
        'particulars': 'Mehta Textiles',
        'narration': 'NEFT CR-MEHTA',
        'debit': '59000.00',
        'credit': '0.00',
      },
    ],
    totals: {},
  );

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final _scope = CompanyScope(
  company: Company.fromJson({'id': 1, 'name': 'Test Co'}),
  fy: FinancialYear.fromJson({'id': 1, 'label': '2026-27', 'start_date': '2026-04-01', 'end_date': '2027-03-31'}),
);

/// APP-BNK-01 Bank Book and APP-BNK-02 bank statement import.
void main() {
  Future<void> pump(WidgetTester t, Widget home, {_Repo? repo, bool canImport = true}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(360 * 3, 1400 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          companyScopeProvider.overrideWithValue(_scope),
          sessionProvider.overrideWith(() => _Session(canImport)),
          reportRepositoryProvider.overrideWithValue(_Reports()),
          if (repo != null) bankStatementRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(theme: AppTheme.build(AppThemeKey.aristo), home: home),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('password, check, save', (t) async {
    final repo = _Repo();
    await pump(t, const ImportStatementScreen(), repo: repo);
    expect(find.textContaining('Total: 0 entries'), findsOneWidget);
    await t.tap(find.textContaining('Waiting for its password'));
    await t.pumpAndSettle();
    expect(find.text('This PDF needs its password'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'wrong');
    await t.tap(find.text('Open PDF'));
    await t.pumpAndSettle();
    expect(find.text('This PDF needs its password'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'rame1402');
    await t.tap(find.text('Open PDF'));
    await t.pumpAndSettle();
    expect(find.byType(Checkbox), findsNWidgets(3)); // select all, and none on the one already in the books
    expect(find.text('Already in your books'), findsOneWidget);
    expect(find.text('Check amount'), findsOneWidget);
    expect(find.text('Save 2 entries in Bank Book'), findsOneWidget);
    expect(find.text('1 without a ledger'), findsOneWidget);

    // The first box selects all; the next one is the first entry.
    await t.tap(find.byType(Checkbox).at(1));
    await t.pump(const Duration(seconds: 6)); // the message at the bottom goes away
    await t.pumpAndSettle();
    await t.tap(find.text("Don't save"));
    await t.pumpAndSettle();
    expect(repo.calls.last, 'choose [1] false');
    expect(find.text("Won't be saved"), findsOneWidget);
    expect(find.text('Save 1 entry in Bank Book'), findsOneWidget);

    await t.tap(find.text('Save 1 entry in Bank Book'));
    await t.pumpAndSettle();
    expect(find.text('Saved 2 entries in the Bank Book. 1 went to Suspense A/c.'), findsOneWidget);
    expect(find.text('Saved · Suspense A/c'), findsOneWidget);
    expect(find.byType(Checkbox), findsNWidgets(3)); // saved entries can still get another ledger
  });

  testWidgets('search, select all found and assign one ledger', (t) async {
    final assigned = <List<int>>[];
    await pump(
      t,
      Scaffold(
        body: StatementReview(
          statement: BankStatement(
            _statement([_line(1), _line(2, ledger: 'Nilkanth Stores'), _line(3, status: 'imported')]),
          ),
          onAssign: (ids) async {
            assigned.add(ids);
            return true;
          },
          onChoose: (_, _) async => true,
          onPickLedger: (_) {},
          onSave: () {},
          onAnother: () {},
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'patel suspense');
    await t.pumpAndSettle();
    expect(find.text('Select all 2 found'), findsOneWidget);
    expect(find.textContaining('2 of 3 entries'), findsOneWidget);
    await t.tap(find.text('Select all 2 found'));
    await t.pumpAndSettle();
    await t.tap(find.text('Assign ledger to 2 selected'));
    await t.pumpAndSettle();
    expect(assigned, [
      [1, 3],
    ]);
    expect(find.textContaining('selected'), findsNothing);

    // Another search drops the selection, so hidden entries are never changed.
    await t.tap(find.text('Select all 2 found'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '88,500');
    await t.pumpAndSettle();
    expect(find.textContaining('selected'), findsNothing);
    expect(find.text('Select all 1 found'), findsOneWidget);
  });

  testWidgets('a locked PDF is dropped when another file is chosen', (t) async {
    final repo = _Repo();
    await pump(t, const ImportStatementScreen(), repo: repo);
    await t.tap(find.textContaining('Waiting for its password'));
    await t.pumpAndSettle();
    await t.tap(find.text('Choose another file'));
    await t.pumpAndSettle();
    expect(repo.calls, ['discard']);
    expect(find.text('Read statement'), findsOneWidget);
  });

  testWidgets('only admins see the import in the Bank Book', (t) async {
    await pump(t, ReportScreen(def: reportByKey('bank-book')!));
    expect(find.text('Import bank statement'), findsOneWidget);
    expect(find.text('Mehta Textiles'), findsOneWidget);
    expect(find.text('NEFT CR-MEHTA'), findsOneWidget);
    expect(find.text('+ 59,000.00'), findsOneWidget);
    expect(find.textContaining('HDFC Current A/c'), findsOneWidget);
  });

  testWidgets('a business owner does not', (t) async {
    await pump(t, ReportScreen(def: reportByKey('bank-book')!), canImport: false);
    expect(find.text('Mehta Textiles'), findsOneWidget);
    expect(find.text('Import bank statement'), findsNothing);
  });
}
