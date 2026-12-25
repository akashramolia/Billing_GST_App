import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/context/app_context.dart';
import '../../../core/network/api_client.dart';
import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart' show displayDate;

/// One entry of a bank statement (APP-BNK-02).
class StatementLine {
  const StatementLine(this.raw);
  final Map<String, dynamic> raw;

  int get id => raw.intOf('id');
  DateTime? get date => raw.dateOrNull('date');
  String get narration => raw.str('narration');
  String? get reference => raw.strOrNull('reference');
  Decimal get withdrawal => raw.dec('withdrawal');
  Decimal get deposit => raw.dec('deposit');
  bool get isDeposit => deposit > Decimal.zero;
  Decimal get amount => isDeposit ? deposit : withdrawal;
  int? get ledgerId => raw.intOrNull('counter_ledger_id');
  String? get ledgerName => raw.strOrNull('counter_ledger_name');
  bool get selected => raw.boolOf('selected');
  String? get error => raw.strOrNull('error');
  int? get voucherId => raw.intOrNull('voucher_id');
  String? get voucherType => raw.strOrNull('voucher_type');
  String? get voucherNumber => raw.strOrNull('voucher_number');

  String get status => raw.str('status', 'new');
  bool get isSaved => status == 'imported';

  /// Saved entries and entries of an earlier statement cannot be changed here.
  bool get isOpen => !isSaved && status != 'duplicate';

  /// Entries of an earlier statement, and saved ones whose voucher was deleted, cannot be selected.
  bool get canPick => status != 'duplicate' && (!isSaved || voucherId != null);

  /// Every word of [query] is in the text, reference, date, amount, ledger or voucher number (same as the web).
  bool matches(String query) {
    final text = [
      narration,
      reference ?? '',
      displayDate(date),
      amount.toStringAsFixed(2),
      formatInr(amount, symbol: false),
      ledgerName ?? 'Suspense A/c',
      voucherNumber ?? '',
    ].join(' ').toLowerCase();
    return query.toLowerCase().split(RegExp(r'\s+')).every(text.contains);
  }

  /// The amount does not agree with the balance printed beside it.
  bool get isDoubtful => raw['balance_ok'] == false;
}

/// A statement as the server read it. `needsPassword` = the PDF is still locked.
class BankStatement {
  const BankStatement(this.raw);
  final Map<String, dynamic> raw;

  int get id => raw.intOf('id');
  String get ledgerName => raw.str('ledger_name');
  String get fileName => raw.str('file_name');
  bool get needsPassword => raw.boolOf('needs_password');
  bool get accountMismatch => raw.boolOf('account_mismatch');
  DateTime? get from => raw.dateOrNull('from');
  DateTime? get to => raw.dateOrNull('to');
  Decimal? get opening => raw.decOrNull('opening');
  Decimal? get closing => raw.decOrNull('closing');
  int get linesCount => raw.intOrNull('lines_count') ?? lines.length;
  int get savedCount => raw.intOrNull('saved_count') ?? lines.where((l) => l.isSaved).length;

  List<StatementLine> get lines => raw.listOfMaps('lines').map(StatementLine.new).toList();
}

/// Bank accounts to choose from and the statements read before.
class BankStatements {
  const BankStatements({this.accounts = const [], this.earlier = const []});
  final List<(int, String)> accounts;
  final List<BankStatement> earlier;

  factory BankStatements.fromJson(Map<String, dynamic> j) => BankStatements(
    accounts: [
      for (final a in j.mapOrNull('meta')?.listOfMaps('accounts') ?? const <Map<String, dynamic>>[])
        (a.intOf('id'), a.str('name')),
    ],
    earlier: j.listOfMaps('data').map(BankStatement.new).toList(),
  );
}

/// What was saved: `imported`, `failed` (kept in the list with a reason) and `suspense` (no ledger chosen).
typedef ImportResult = ({BankStatement statement, int imported, int failed, int suspense});

/// `skipped` = not going to be saved; `failed` = kept as it was, with the reason on the entry.
typedef AssignResult = ({BankStatement statement, int changed, int skipped, int failed});

class BankStatementRepository {
  BankStatementRepository(this._api, this._scope);
  final ApiClient _api;
  final CompanyScope _scope;

  String _path([String rest = '']) => _scope.path('/bank-statements$rest');

  Future<BankStatements> list() async =>
      BankStatements.fromJson((await _api.get(_path()) as Map).cast<String, dynamic>());

  Future<BankStatement> upload(int ledgerId, File file) async =>
      BankStatement(await _api.upload(_path(), 'file', file, fields: {'ledger_id': ledgerId}));

  Future<BankStatement> get(int id) async => BankStatement(await _api.getData(_path('/$id')));

  Future<BankStatement> unlock(int id, String password) async =>
      BankStatement(await _api.postData(_path('/$id/password'), data: {'password': password}));

  Future<BankStatement> setLedger(int id, int line, int? ledgerId) async =>
      BankStatement(await _api.putData(_path('/$id/lines/$line'), data: {'counter_ledger_id': ledgerId}));

  /// Whether Save takes these entries.
  Future<BankStatement> choose(int id, List<int> lines, bool save) async =>
      BankStatement(await _api.putData(_path('/$id/lines'), data: {'line_ids': lines, 'selected': save}));

  /// One ledger for all these entries, saved ones included.
  Future<AssignResult> assign(int id, List<int> lines, int ledgerId) async {
    final body = await _api.put(_path('/$id/lines'), data: {'line_ids': lines, 'counter_ledger_id': ledgerId});
    final r = body.mapOrNull('meta')?.mapOrNull('result') ?? const <String, dynamic>{};
    return (
      statement: BankStatement(unwrapData(body)),
      changed: r.intOrNull('changed') ?? 0,
      skipped: r.intOrNull('skipped') ?? 0,
      failed: r.intOrNull('failed') ?? 0,
    );
  }

  Future<ImportResult> save(int id) async {
    final body = (await _api.post(_path('/$id/commit')) as Map).cast<String, dynamic>();
    final r = body.mapOrNull('meta')?.mapOrNull('result') ?? const <String, dynamic>{};
    return (
      statement: BankStatement(unwrapData(body)),
      imported: r.intOrNull('imported') ?? 0,
      failed: r.intOrNull('failed') ?? 0,
      suspense: r.intOrNull('suspense') ?? 0,
    );
  }

  Future<void> discard(int id) => _api.delete(_path('/$id'));
}

final bankStatementRepositoryProvider = Provider(
  (ref) => BankStatementRepository(ref.watch(apiClientProvider), ref.watch(companyScopeProvider)),
);

final bankStatementsProvider = FutureProvider.autoDispose<BankStatements>(
  (ref) => ref.watch(bankStatementRepositoryProvider).list(),
);
