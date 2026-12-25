import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/files/pick_file.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/search_picker.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';
import '../../masters/presentation/pickers.dart';
import '../data/bank_statement.dart';

/// "Saved 12 entries. 3 went to Suspense A/c." (same facts as the web).
String importResultLine(ImportResult r) => [
  'Saved ${r.imported} ${r.imported == 1 ? 'entry' : 'entries'} in the Bank Book.',
  if (r.suspense > 0) '${r.suspense} went to Suspense A/c.',
  if (r.failed > 0) '${r.failed} could not be saved, see the list.',
].join(' ');

/// "12 entries moved to Rent." and what was left out (same facts as the web).
String assignResultLine(AssignResult r, String ledger) => [
  '${r.changed} ${r.changed == 1 ? 'entry' : 'entries'} moved to $ledger.',
  if (r.skipped > 0) '${r.skipped} left out, because they will not be saved.',
  if (r.failed > 0) '${r.failed} could not be changed, see the list.',
].join(' ');

/// Bank Book → Import bank statement (APP-BNK-02, web T-231). Only for admins inside a subscriber's books;
/// the server refuses everyone else. PDF → password if needed → check the entries → save.
class ImportStatementScreen extends ConsumerStatefulWidget {
  const ImportStatementScreen({super.key});
  @override
  ConsumerState<ImportStatementScreen> createState() => _ImportStatementScreenState();
}

class _ImportStatementScreenState extends ConsumerState<ImportStatementScreen> {
  static const _maxBytes = 10 * 1024 * 1024;

  (int, String)? _account;
  File? _file;
  BankStatement? _statement;
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  BankStatementRepository get _repo => ref.read(bankStatementRepositoryProvider);

  /// Runs a call that answers with the statement, and shows it.
  Future<bool> _run(Future<BankStatement> Function() call) async {
    final next = await runWithProgress(context, call);
    if (next == null || !mounted) return false;
    setState(() => _statement = next);
    return true;
  }

  Future<void> _pickAccount(List<(int, String)> accounts) async {
    final a = await showSearchPicker<(int, String)>(
      context,
      title: 'Select bank account',
      search: (s) async => accounts.where((x) => x.$2.toLowerCase().contains(s.toLowerCase())).toList(),
      label: (x) => x.$2,
    );
    if (a != null && mounted) setState(() => _account = a);
  }

  Future<void> _pickFile() async {
    final file = await pickLocalFile(['pdf']);
    if (file == null || !mounted) return;
    if (await file.length() > _maxBytes) {
      if (mounted) showSnack(context, 'File must be 10 MB or smaller', error: true);
      return;
    }
    if (mounted) setState(() => _file = file);
  }

  Future<void> _unlock() async {
    if (_password.text.isEmpty) return;
    if (await _run(() => _repo.unlock(_statement!.id, _password.text))) _password.clear();
  }

  Future<void> _save() async {
    final result = await runWithProgress(context, () => _repo.save(_statement!.id));
    if (result == null || !mounted) return;
    setState(() => _statement = result.statement);
    showSnack(context, importResultLine(result), error: result.imported == 0);
  }

  Future<void> _pickLedger(StatementLine line) async {
    final l = await pickLedger(context, ref);
    if (l != null && mounted) await _run(() => _repo.setLedger(_statement!.id, line.id, l.id));
  }

  /// True when done, so the list clears its selection.
  Future<bool> _assign(List<int> lines) async {
    final l = await pickLedger(context, ref);
    if (l == null || !mounted) return false;
    final r = await runWithProgress(context, () => _repo.assign(_statement!.id, lines, l.id));
    if (r == null || !mounted) return false;
    setState(() => _statement = r.statement);
    showSnack(context, assignResultLine(r, l.name), error: r.failed > 0);
    return true;
  }

  /// Back to the first step. A PDF still waiting for its password is dropped on the server.
  Future<void> _another() async {
    final s = _statement;
    if (s != null && s.needsPassword) {
      await runWithProgress(context, () => _repo.discard(s.id).then((_) => true));
    }
    if (!mounted) return;
    _password.clear();
    setState(() {
      _statement = null;
      _file = null;
    });
    ref.invalidate(bankStatementsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final s = _statement;
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Import bank statement'),
      body: s == null
          ? _choose()
          : s.needsPassword
          ? _askPassword(s)
          : StatementReview(
              statement: s,
              onAssign: _assign,
              onChoose: (lines, save) => _run(() => _repo.choose(s.id, lines, save)),
              onPickLedger: _pickLedger,
              onSave: _save,
              onAnother: _another,
            ),
    );
  }

  Widget _choose() => AsyncView<BankStatements>(
    value: ref.watch(bankStatementsProvider),
    onRetry: () => ref.invalidate(bankStatementsProvider),
    builder: (all) => ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        CardSection(
          'Statement',
          children: [
            NavRow(
              icon: Icons.account_balance_outlined,
              title: _account?.$2 ?? 'Choose the bank account',
              subtitle: all.accounts.isEmpty ? 'Add it under Ledgers, in the group Bank Accounts' : 'Bank account',
              onTap: all.accounts.isEmpty ? null : () => _pickAccount(all.accounts),
            ),
            NavRow(
              icon: Icons.picture_as_pdf_outlined,
              color: Accents.red,
              title: _file == null ? 'Choose the statement PDF' : _file!.uri.pathSegments.last,
              subtitle: 'Of any bank. It can be password protected.',
              onTap: _pickFile,
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: FilledButton.icon(
            icon: const Icon(Icons.document_scanner_outlined),
            label: const Text('Read statement'),
            onPressed: _account == null || _file == null ? null : () => _run(() => _repo.upload(_account!.$1, _file!)),
          ),
        ),
        if (all.earlier.isNotEmpty)
          CardSection(
            'Earlier statements',
            count: all.earlier.length,
            children: [
              for (final e in all.earlier)
                NavRow(
                  icon: Icons.description_outlined,
                  title: e.ledgerName,
                  subtitle: e.needsPassword
                      ? '${e.fileName}\nWaiting for its password'
                      : '${displayDate(e.from)} to ${displayDate(e.to)}\n${e.savedCount} of ${e.linesCount} entries saved',
                  onTap: () => _run(() => _repo.get(e.id)),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Text(
                  'Total: ${all.earlier.fold(0, (a, e) => a + e.linesCount)} entries · '
                  '${all.earlier.fold(0, (a, e) => a + e.savedCount)} saved',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
      ],
    ),
  );

  Widget _askPassword(BankStatement s) => ListView(
    padding: const EdgeInsets.only(bottom: 24),
    children: [
      CardSection(
        'This PDF needs its password',
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        children: [
          Text(
            '${s.fileName} is password protected and could not be opened automatically. Enter the password your bank '
            'gave for it. Next time, statements of ${s.ledgerName} will open by themselves.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(labelText: 'PDF password'),
            onSubmitted: (_) => _unlock(),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(icon: const Icon(Icons.lock_open), label: const Text('Open PDF'), onPressed: _unlock),
          TextButton(onPressed: _another, child: const Text('Choose another file')),
        ],
      ),
    ],
  );
}

/// The entries of a statement: search, choose ledgers (one by one or for all selected), save.
/// Totals of the entries shown stay visible at the bottom.
class StatementReview extends StatefulWidget {
  const StatementReview({
    super.key,
    required this.statement,
    required this.onAssign,
    required this.onChoose,
    required this.onPickLedger,
    required this.onSave,
    required this.onAnother,
  });
  final BankStatement statement;
  final Future<bool> Function(List<int> lines) onAssign;
  final Future<bool> Function(List<int> lines, bool save) onChoose;
  final void Function(StatementLine line) onPickLedger;
  final VoidCallback onSave;
  final VoidCallback onAnother;

  @override
  State<StatementReview> createState() => _StatementReviewState();
}

class _StatementReviewState extends State<StatementReview> {
  final _search = TextEditingController();
  final _picked = <int>{};

  @override
  void didUpdateWidget(StatementReview old) {
    super.didUpdateWidget(old);
    if (old.statement.id != widget.statement.id) {
      _picked.clear();
      _search.clear();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _forPicked(Future<bool> Function(List<int> lines) change) async {
    if (await change(_picked.toList()) && mounted) setState(_picked.clear);
  }

  @override
  Widget build(BuildContext context) {
    final statement = widget.statement;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    final lines = statement.lines;
    final ready = lines.where((l) => l.isOpen && l.selected).length;
    final blank = lines.where((l) => l.isOpen && l.selected && l.ledgerId == null).length;
    final doubtful = lines.where((l) => l.isOpen && l.isDoubtful).length;
    final query = _search.text.trim();
    final shown = query.isEmpty ? lines : lines.where((l) => l.matches(query)).toList();
    final pickable = shown.where((l) => l.canPick).map((l) => l.id).toSet();
    final allPicked = pickable.isNotEmpty && _picked.containsAll(pickable);
    final canChoose = lines.any((l) => _picked.contains(l.id) && l.isOpen);
    final deposit = shown.fold(Decimal.zero, (a, l) => a + l.deposit);
    final withdrawal = shown.fold(Decimal.zero, (a, l) => a + l.withdrawal);

    final head = Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(statement.ledgerName, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(
            [
              '${displayDate(statement.from)} to ${displayDate(statement.to)}',
              if (statement.opening != null) 'opening ${formatInr(statement.opening!)}',
              if (statement.closing != null) 'closing ${formatInr(statement.closing!)}',
            ].join(' · '),
            style: muted,
          ),
          if (statement.accountMismatch) ...[
            const SizedBox(height: 8),
            Text(
              'The account number on this statement is not the one saved on ${statement.ledgerName}. '
              'Check that you chose the right bank account.',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
          if (doubtful > 0) ...[
            const SizedBox(height: 8),
            Text(
              '$doubtful ${doubtful == 1 ? 'entry does' : 'entries do'} not agree with the printed balance. '
              'Compare the amounts marked "Check amount" with the PDF.',
              style: const TextStyle(color: AristoColors.orange),
            ),
          ],
          if (ready > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Check the ledger of each entry, then save. Entries left without a ledger go to Suspense A/c, '
              'and you can move them later.',
              style: muted,
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _search,
            decoration: InputDecoration(
              hintText: 'Search name, amount, date, ledger…',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        _search.clear();
                        _picked.clear();
                      }),
                    ),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
            // Entries that are no longer shown must not stay selected.
            onChanged: (_) => setState(_picked.clear),
          ),
          if (pickable.isNotEmpty)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              dense: true,
              title: Text(
                query.isEmpty ? 'Select all ${pickable.length}' : 'Select all ${pickable.length} found',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              value: allPicked,
              onChanged: (v) => setState(() => v ?? false ? _picked.addAll(pickable) : _picked.clear()),
            ),
          if (shown.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 14), child: Text('Nothing matches your search.')),
        ],
      ),
    );

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 12),
            itemCount: shown.length + 1,
            itemBuilder: (c, i) => i == 0
                ? head
                : _LineCard(
                    line: shown[i - 1],
                    picked: _picked.contains(shown[i - 1].id),
                    onPicked: (v) => setState(() => v ? _picked.add(shown[i - 1].id) : _picked.remove(shown[i - 1].id)),
                    onPickLedger: () => widget.onPickLedger(shown[i - 1]),
                  ),
          ),
        ),
        Material(
          color: theme.colorScheme.surface,
          elevation: 8,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${shown.length}${query.isEmpty ? '' : ' of ${lines.length}'} ${lines.length == 1 ? 'entry' : 'entries'} · '
                    'Deposit ${formatInr(deposit)} · Withdrawal ${formatInr(withdrawal)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (_picked.isEmpty && blank > 0) Text('$blank without a ledger', style: muted),
                  const SizedBox(height: 8),
                  if (_picked.isNotEmpty) ...[
                    FilledButton.icon(
                      icon: const Icon(Icons.menu_book_outlined),
                      label: Text('Assign ledger to ${_picked.length} selected'),
                      onPressed: () => _forPicked(widget.onAssign),
                    ),
                    if (canChoose)
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => _forPicked((ids) => widget.onChoose(ids, false)),
                              child: const Text("Don't save"),
                            ),
                          ),
                          Expanded(
                            child: TextButton(
                              onPressed: () => _forPicked((ids) => widget.onChoose(ids, true)),
                              child: const Text('Save these'),
                            ),
                          ),
                        ],
                      ),
                  ] else if (ready > 0)
                    FilledButton.icon(
                      icon: const Icon(Icons.check),
                      label: Text('Save $ready ${ready == 1 ? 'entry' : 'entries'} in Bank Book'),
                      onPressed: widget.onSave,
                    ),
                  if (_picked.isEmpty)
                    TextButton(onPressed: widget.onAnother, child: const Text('Import another statement')),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({required this.line, required this.picked, required this.onPicked, required this.onPickLedger});
  final StatementLine line;
  final bool picked;
  final ValueChanged<bool> onPicked;
  final VoidCallback onPickLedger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    final voucher = line.voucherId == null || line.voucherType == null
        ? null
        : TextButton(
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
            onPressed: () => context.push('/vouchers/${line.voucherType}/${line.voucherId}'),
            child: Text(line.voucherNumber ?? 'Open voucher'),
          );
    return OutlineCard(
      padding: const EdgeInsets.fromLTRB(4, 6, 14, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: line.canPick
                ? Checkbox(value: picked, semanticLabel: 'Select this entry', onChanged: (v) => onPicked(v ?? false))
                : const SizedBox.shrink(),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: Text(displayDate(line.date), style: muted)),
                    Text(
                      '${line.isDeposit ? '+' : '−'} ${formatInr(line.amount)}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: line.isDeposit ? const Color(0xFF15803D) : AristoColors.figure(theme),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(line.narration),
                if (line.reference != null) Text('Ref ${line.reference}', style: muted),
                const SizedBox(height: 6),
                if (line.isSaved || line.voucherId != null)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          line.isSaved ? 'Saved · ${line.ledgerName ?? 'Suspense A/c'}' : 'Already in your books',
                          style: line.isSaved
                              ? const TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.w600)
                              : muted,
                        ),
                      ),
                      ?voucher,
                    ],
                  ),
                if (line.isOpen && !line.selected && line.voucherId == null) Text("Won't be saved", style: muted),
                if (line.isOpen && line.selected)
                  ActionChip(
                    avatar: const Icon(Icons.menu_book_outlined, size: 16),
                    label: Text(line.ledgerName ?? 'Suspense A/c · choose ledger'),
                    onPressed: onPickLedger,
                  ),
                if (line.error != null) Text(line.error!, style: TextStyle(color: theme.colorScheme.error)),
                if (line.isOpen && line.isDoubtful)
                  const Text(
                    'Check amount',
                    style: TextStyle(color: AristoColors.orange, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
