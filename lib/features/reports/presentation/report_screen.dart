import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/access.dart';
import '../../../app/theme.dart';
import '../../../core/auth/session.dart';
import '../../../core/context/app_context.dart';
import '../../../core/files/file_service.dart';
import '../../../core/files/pick_file.dart';
import '../../../core/files/save_or_share.dart';
import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/search_picker.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';
import '../../masters/data/master_repositories.dart';
import '../../masters/data/models.dart';
import '../../masters/presentation/pickers.dart';
import '../../masters/presentation/statement_view.dart';
import '../../vouchers/presentation/pdf_view_screen.dart';
import '../data/final_statement.dart';
import '../data/report_catalog.dart';
import '../data/report_repository.dart';
import 'final_statement_view.dart';
import 'report_view.dart';

export 'report_view.dart' show formatCell;

/// Pinned reports, shown first on the reports menu (long-press a report, or the star on a report, to pin).
class PinnedReports extends AsyncNotifier<List<String>> {
  static const _prefsKey = 'pinned_reports';

  @override
  Future<List<String>> build() async => (await SharedPreferences.getInstance()).getStringList(_prefsKey) ?? const [];

  Future<void> toggle(String key) async {
    final list = [...(state.value ?? const <String>[])];
    list.contains(key) ? list.remove(key) : list.add(key);
    state = AsyncData(list);
    await (await SharedPreferences.getInstance()).setStringList(_prefsKey, list);
  }
}

final pinnedReportsProvider = AsyncNotifierProvider<PinnedReports, List<String>>(PinnedReports.new);

/// Colour of a main heading on the reports menu.
Color headingColor(BuildContext context, String heading) => switch (heading) {
  'Reports' => Theme.of(context).colorScheme.primary,
  'Admin report' => const Color(0xFF0E9F6E),
  'GST utility' => const Color(0xFF7C3AED),
  _ => AristoColors.orange,
};

/// Reports menu (APP-RPT-02, redesigned in APP-RPT-05): search, pinned reports, tiles by section.
class ReportsMenuScreen extends ConsumerStatefulWidget {
  const ReportsMenuScreen({super.key});

  @override
  ConsumerState<ReportsMenuScreen> createState() => _ReportsMenuScreenState();
}

class _ReportsMenuScreenState extends ConsumerState<ReportsMenuScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _query.trim().toLowerCase();
    final access = ref.watch(accessProvider);
    bool allowed(ReportDef r) => access.can(reportNeeds(r.key));
    final sections = [
      for (final m in kReportMenu)
        (
          m,
          [
            for (final k in m.keys)
              if (reportByKey(k) case final r? when allowed(r) && (q.isEmpty || r.title.toLowerCase().contains(q))) r,
          ],
        ),
    ].where((s) => s.$2.isNotEmpty).toList();
    final pinned = ref.watch(pinnedReportsProvider).value ?? const <String>[];
    final pinnedDefs = [
      for (final k in pinned)
        if (reportByKey(k) case final r? when allowed(r)) r,
    ];

    return Scaffold(
      appBar: const CompanyAppBar(title: 'Reports'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search reports',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (pinnedDefs.isNotEmpty && q.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  const Icon(Icons.star, size: 16, color: AristoColors.orange),
                  const SizedBox(width: 4),
                  Text(
                    'Pinned',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: AristoColors.orange,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final d in pinnedDefs)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(d.title),
                        backgroundColor: const Color(0xFFFFF4E5),
                        side: const BorderSide(color: Color(0xFFF6D3A1)),
                        labelStyle: const TextStyle(color: Color(0xFF9A5A05), fontWeight: FontWeight.w600),
                        onPressed: () => context.push('/reports/${d.key}'),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (sections.isEmpty)
            SizedBox(
              height: 240,
              child: EmptyView(message: q.isEmpty ? 'Your role has no reports' : 'No report matches your search'),
            ),
          for (final (n, (menu, reports)) in sections.indexed) ...[
            if (n == 0 || sections[n - 1].$1.heading != menu.heading)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: Text(
                  menu.heading,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: headingColor(context, menu.heading),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: headingColor(context, menu.heading), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(menu.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 6),
                  Text('${reports.length}', style: theme.textTheme.labelSmall?.copyWith(color: AristoColors.muted)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: LayoutBuilder(
                builder: (context, c) {
                  final perRow = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 600 ? 3 : 2);
                  final w = (c.maxWidth - 8 * (perRow - 1)) / perRow;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final r in reports)
                        SizedBox(
                          width: w,
                          height: 58,
                          child: _ReportTile(
                            def: r,
                            color: headingColor(context, menu.heading),
                            pinned: pinned.contains(r.key),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Text(
              'Tip: long-press a report to pin it at the top.',
              style: theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportTile extends ConsumerWidget {
  const _ReportTile({required this.def, required this.color, required this.pinned});
  final ReportDef def;
  final Color color;
  final bool pinned;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: .4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/reports/${def.key}'),
        onLongPress: () async {
          await ref.read(pinnedReportsProvider.notifier).toggle(def.key);
          if (!context.mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(pinned ? 'Unpinned ${def.title}' : 'Pinned ${def.title}')));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Icon(Icons.table_chart_outlined, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  def.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                ),
              ),
              if (pinned) const Icon(Icons.star, size: 14, color: AristoColors.orange),
            ],
          ),
        ),
      ),
    );
  }
}

/// Generic report viewer (APP-RPT-01, redesigned in APP-RPT-05):
/// period + filter chips → summary card → row cards (phone) or table (tablet) → totals bar with PDF / Excel.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key, required this.def, this.initial = const {}});
  final ReportDef def;
  final Map<String, String> initial;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  DateTime? _from;
  DateTime? _to;
  DateTime? _asOn;
  String? _groupBy;
  String? _tab;
  bool _monthly = false;

  /// GST returns: month (YYYY-MM) and the picked choices by parameter.
  late String _month;
  final Map<String, String> _choices = {};
  StatementOptions _st = const StatementOptions();
  final Map<ReportFilter, (int, String)> _picked = {};
  Future<ReportResult>? _future;

  // Search and sort happen on the phone, over the rows already loaded.
  bool _searching = false;
  String _query = '';
  ReportColumn? _sort;
  bool _desc = true;

  ReportDef get def => widget.def;

  static const _filterParam = {
    ReportFilter.party: 'party_id',
    ReportFilter.customer: 'party_id',
    ReportFilter.supplier: 'party_id',
    ReportFilter.product: 'product_id',
    ReportFilter.category: 'category_id',
    ReportFilter.ledger: 'ledger_id',
    ReportFilter.group: 'group_id',
    ReportFilter.bank: 'ledger_id',
  };

  @override
  void initState() {
    super.initState();
    final fy = ref.read(companyScopeProvider).fy;
    final now = DateTime.now();
    _from = DateTime.tryParse(widget.initial['from'] ?? '') ?? fy.startDate;
    _to =
        DateTime.tryParse(widget.initial['to'] ?? '') ??
        (fy.contains(now) ? DateTime(now.year, now.month, now.day) : fy.endDate);
    _asOn = _to;
    // A return is filed for the month before.
    _month = widget.initial['return_month'] ?? monthKey(DateTime(now.year, now.month - 1));
    for (final c in def.choices) {
      _choices[c.param] = widget.initial[c.param] ?? c.options.first.$1;
    }
    _groupBy = def.groupBy.firstOrNull?.$1;
    _tab = def.tabs.firstOrNull?.$1;
    for (final f in def.filters) {
      final param = _filterParam[f];
      final id = int.tryParse(widget.initial[param] ?? '');
      if (id != null) _picked[f] = (id, widget.initial['${param}_name'] ?? '#$id');
    }
    _run();
  }

  Map<String, Object?> get _params => {
    if (def.filters.contains(ReportFilter.dateRange)) ...{
      'from': _from == null ? null : apiDate(_from!),
      'to': _to == null ? null : apiDate(_to!),
    },
    if (def.filters.contains(ReportFilter.asOn) && _asOn != null) 'to': apiDate(_asOn!),
    if (def.filters.contains(ReportFilter.returnMonth)) 'return_month': _month,
    for (final e in _choices.entries)
      if (e.value.isNotEmpty) e.key: e.value,
    if (_groupBy != null) 'group_by': _groupBy,
    if (_tab != null) 'side': _tab,
    if (_monthly) 'monthly': 1,
    if (def.statement) ..._st.toParams(),
    for (final e in _picked.entries) _filterParam[e.key]!: e.value.$1,
  };

  Future<void> _statementOptions() async {
    final next = await showModalBottomSheet<StatementOptions>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _StatementOptionsSheet(
        initial: _st,
        balanceSheet: def.key == 'balance-sheet',
        summary: def.key == 'pl-summary',
      ),
    );
    if (next == null) return;
    _st = next;
    _run();
  }

  void _run() {
    final future = ref.read(reportRepositoryProvider).run(def, _params);
    setState(() {
      _future = future;
    });
  }

  Future<void> _export(String format, {bool share = false}) async {
    final file = await runWithProgress(context, () => ref.read(reportRepositoryProvider).export(def, _params, format));
    if (file == null || !mounted) return;
    if (format == 'pdf' && !share) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfViewScreen(file: file, title: def.title),
        ),
      );
    } else if (format == 'json') {
      await saveOrShareFile(
        context,
        ref,
        file,
        title: 'File for the GST portal ready',
        mimeType: 'application/json',
        subject: def.title,
      );
    } else {
      await ref.read(fileServiceProvider).share(file, subject: def.title);
    }
  }

  Future<void> _pickMonth() async {
    final picked = await _pickOne('Month', [for (final m in returnMonths(DateTime.now())) (m, monthLabel(m))], _month);
    if (picked == null) return;
    _month = picked;
    _run();
  }

  Future<void> _pickChoice(ReportChoice c) async {
    final picked = await _pickOne(c.label, c.options, _choices[c.param]!);
    if (picked == null) return;
    _choices[c.param] = picked;
    _sort = null;
    _run();
  }

  Future<String?> _pickOne(String title, List<(String, String)> options, String current) =>
      showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (c) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .7),
            child: ListView(
              shrinkWrap: true,
              children: [
                ListTile(title: Text(title, style: Theme.of(c).textTheme.titleMedium)),
                for (final o in options)
                  ListTile(
                    title: Text(o.$2),
                    trailing: o.$1 == current ? Icon(Icons.check, color: Theme.of(c).colorScheme.primary) : null,
                    onTap: () => Navigator.pop(c, o.$1),
                  ),
              ],
            ),
          ),
        ),
      );

  Future<void> _uploadStatement() async {
    final file = await pickLocalFile(['json']);
    if (file == null || !mounted) return;
    final r = await runWithProgress(
      context,
      () => ref.read(reportRepositoryProvider).uploadStatement(def.upload!, file, _month),
    );
    if (r == null || !mounted) return;
    // Show the month the file is of.
    _month = r.strOrNull('month') ?? _month;
    showSnack(context, '${def.title} of ${monthLabel(_month)}: ${r.intOf('lines_count')} bills read');
    _run();
  }

  Future<void> _exportSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Export', style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              _ExportOption(
                color: const Color(0xFFDC2626),
                badge: 'PDF',
                title: 'PDF',
                subtitle: 'Print-ready A4 with your company header',
                onTap: () => Navigator.pop(c, 'pdf'),
              ),
              _ExportOption(
                color: const Color(0xFF15803D),
                badge: 'XLS',
                title: 'Excel',
                subtitle: 'Formatted sheet with totals and filters',
                onTap: () => Navigator.pop(c, 'xlsx'),
              ),
              if (def.portalFile)
                _ExportOption(
                  color: const Color(0xFF7C3AED),
                  badge: 'JSON',
                  title: 'File for the GST portal',
                  subtitle: 'JSON file to upload on the portal. Check it in the offline tool first',
                  onTap: () => Navigator.pop(c, 'json'),
                ),
              _ExportOption(
                color: Theme.of(c).colorScheme.primary,
                icon: Icons.share,
                title: 'Share PDF',
                subtitle: 'WhatsApp, email and more',
                onTap: () => Navigator.pop(c, 'share'),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null) return;
    await _export(choice == 'share' ? 'pdf' : choice, share: choice == 'share');
  }

  Future<void> _periodSheet() async {
    final fy = ref.read(companyScopeProvider).fy;
    final result = await showModalBottomSheet<(DateTime, DateTime)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          _PeriodSheet(from: _from ?? fy.startDate, to: _to ?? fy.endDate, fyStart: fy.startDate, fyEnd: fy.endDate),
    );
    if (result == null) return;
    _from = result.$1;
    _to = result.$2;
    _run();
  }

  Future<void> _pickAsOn() async {
    final fy = ref.read(companyScopeProvider).fy;
    final d = await showDatePicker(
      context: context,
      initialDate: _asOn ?? DateTime.now(),
      firstDate: DateTime(fy.startDate.year - 5),
      lastDate: DateTime(fy.endDate.year + 1, 12, 31),
      helpText: 'As on',
    );
    if (d == null) return;
    _asOn = d;
    _run();
  }

  Future<void> _pickFilter(ReportFilter f) async {
    (int, String)? chosen;
    switch (f) {
      case ReportFilter.customer:
      case ReportFilter.supplier:
        final l = await pickParty(context, ref, customer: f == ReportFilter.customer);
        if (l != null) chosen = (l.id, l.name);
      case ReportFilter.party:
      case ReportFilter.ledger:
        final l = await pickLedger(context, ref);
        if (l != null) chosen = (l.id, l.name);
      case ReportFilter.bank:
        final list = await ref.read(bankLedgersProvider.future);
        if (!mounted) return;
        final l = await showSearchPicker<Ledger>(
          context,
          title: 'Select bank account',
          search: (s) async => list.where((x) => x.name.toLowerCase().contains(s.toLowerCase())).toList(),
          label: (x) => x.name,
        );
        if (l != null) chosen = (l.id, l.name);
      case ReportFilter.product:
        final p = await pickProduct(context, ref);
        if (p != null) chosen = (p.id, p.name);
      case ReportFilter.category:
        final cats = await ref.read(categoriesProvider.future);
        if (!mounted) return;
        final c = await showSearchPicker<Category>(
          context,
          title: 'Select category',
          search: (s) async => cats.where((x) => x.name.toLowerCase().contains(s.toLowerCase())).toList(),
          label: (x) => x.name,
        );
        if (c != null) chosen = (c.id, c.name);
      case ReportFilter.group:
        final g = await pickGroup(context, ref);
        if (g != null) chosen = (g.id, g.name);
      case ReportFilter.dateRange:
      case ReportFilter.asOn:
      case ReportFilter.returnMonth:
        return;
    }
    if (chosen != null) {
      _picked[f] = chosen;
      _run();
    }
  }

  String _filterLabel(ReportFilter f) => switch (f) {
    ReportFilter.customer => 'Customer',
    ReportFilter.supplier => 'Supplier',
    ReportFilter.party => 'Party',
    ReportFilter.ledger => 'Ledger',
    ReportFilter.bank => 'Bank account',
    ReportFilter.product => 'Product',
    ReportFilter.category => 'Category',
    ReportFilter.group => 'Group',
    _ => '',
  };

  Widget _chip(Widget child) => Padding(padding: const EdgeInsets.only(right: 8), child: child);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pinned = (ref.watch(pinnedReportsProvider).value ?? const <String>[]).contains(def.key);
    final chipFilters = def.filters
        .where((f) => f != ReportFilter.dateRange && f != ReportFilter.asOn && f != ReportFilter.returnMonth)
        .toList();
    final hasDates = def.filters.contains(ReportFilter.dateRange);
    final hasAsOn = def.filters.contains(ReportFilter.asOn);
    final active = BorderSide(color: theme.colorScheme.primary);

    return Scaffold(
      appBar: CompanyAppBar(
        title: def.title,
        actions: [
          IconButton(tooltip: 'Export', icon: const Icon(Icons.file_download_outlined), onPressed: _exportSheet),
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (v) {
              if (v == 'search') {
                setState(() {
                  _searching = !_searching;
                  if (!_searching) _query = '';
                });
              } else if (v == 'pin') {
                ref.read(pinnedReportsProvider.notifier).toggle(def.key);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'search',
                child: ListTile(
                  leading: Icon(_searching ? Icons.search_off : Icons.search),
                  title: Text(_searching ? 'Close search' : 'Search in report'),
                ),
              ),
              PopupMenuItem(
                value: 'pin',
                child: ListTile(
                  leading: Icon(pinned ? Icons.star : Icons.star_border, color: AristoColors.orange),
                  title: Text(pinned ? 'Unpin from Reports' : 'Pin to Reports'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Search in this report',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
          if (def.tabs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: SegmentedButton<String>(
                segments: [for (final t in def.tabs) ButtonSegment(value: t.$1, label: Text(t.$2))],
                selected: {_tab!},
                onSelectionChanged: (s) {
                  _tab = s.first;
                  _run();
                },
              ),
            ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              children: [
                if (hasDates && _from != null && _to != null)
                  _chip(
                    ActionChip(
                      avatar: Icon(Icons.calendar_month, size: 16, color: theme.colorScheme.primary),
                      label: Text(periodLabel(_from!, _to!)),
                      side: active,
                      labelStyle: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
                      onPressed: _periodSheet,
                    ),
                  ),
                if (hasAsOn && _asOn != null)
                  _chip(
                    ActionChip(
                      avatar: Icon(Icons.event, size: 16, color: theme.colorScheme.primary),
                      label: Text('As on ${periodLabel(_asOn!, _asOn!)}'),
                      side: active,
                      labelStyle: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
                      onPressed: _pickAsOn,
                    ),
                  ),
                if (def.filters.contains(ReportFilter.returnMonth))
                  _chip(
                    ActionChip(
                      avatar: Icon(Icons.calendar_month, size: 16, color: theme.colorScheme.primary),
                      label: Text(monthLabel(_month)),
                      side: active,
                      labelStyle: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
                      onPressed: _pickMonth,
                    ),
                  ),
                for (final ch in def.choices)
                  _chip(
                    ActionChip(
                      avatar: const Icon(Icons.tune, size: 16),
                      label: Text('${ch.label}: ${ch.options.firstWhere((o) => o.$1 == _choices[ch.param]).$2}'),
                      onPressed: () => _pickChoice(ch),
                    ),
                  ),
                for (final g in def.groupBy)
                  _chip(
                    ChoiceChip(
                      label: Text(g.$2),
                      selected: _groupBy == g.$1,
                      onSelected: (_) {
                        _groupBy = g.$1;
                        _run();
                      },
                    ),
                  ),
                if (def.statement) ...[
                  for (final f in const [('tally', 'Standard'), ('miracle', 'Amount-first')])
                    _chip(
                      ChoiceChip(
                        label: Text(f.$2),
                        selected: _st.style == f.$1,
                        onSelected: (_) {
                          if (_st.style == f.$1) return;
                          _st = _st.withStyle(f.$1);
                          _run();
                        },
                      ),
                    ),
                  _chip(
                    ActionChip(
                      avatar: const Icon(Icons.tune, size: 16),
                      label: const Text('Options'),
                      onPressed: _statementOptions,
                    ),
                  ),
                ],
                if (def.groupBy.isEmpty && hasDates && !def.statement)
                  _chip(
                    FilterChip(
                      label: const Text('Monthly'),
                      selected: _monthly,
                      onSelected: (v) {
                        _monthly = v;
                        _run();
                      },
                    ),
                  ),
                for (final f in chipFilters)
                  _chip(
                    _picked[f] == null
                        ? ActionChip(
                            avatar: const Icon(Icons.add, size: 16),
                            label: Text(_filterLabel(f)),
                            onPressed: () => _pickFilter(f),
                          )
                        : InputChip(
                            label: Text('${_filterLabel(f)}: ${_picked[f]!.$2}'),
                            selected: true,
                            onPressed: () => _pickFilter(f),
                            onDeleted: () {
                              _picked.remove(f);
                              _run();
                            },
                          ),
                  ),
              ],
            ),
          ),
          if (def.upload != null && ref.watch(accessProvider).can('gst_reports.edit'))
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.upload_file),
                  label: Text('Upload ${def.title} file from the GST portal'),
                  onPressed: _uploadStatement,
                ),
              ),
            ),
          if (def.key == 'bank-book' && (ref.watch(sessionProvider).value?.canImportBankStatements ?? false))
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Import bank statement'),
                  onPressed: () async {
                    await context.push('/bank-book/import');
                    if (mounted) _run();
                  },
                ),
              ),
            ),
          Expanded(
            child: FutureBuilder<ReportResult>(
              future: _future,
              builder: (c, snap) {
                if (snap.hasError) return ErrorView(error: snap.error!, onRetry: _run);
                if (snap.connectionState != ConnectionState.done || !snap.hasData) return const LoadingView();
                return _ReportBody(
                  def: def,
                  result: snap.data!,
                  query: _query,
                  sort: _sort,
                  descending: _desc,
                  onSort: (col, desc) => setState(() {
                    _sort = col;
                    _desc = desc;
                  }),
                  onRefresh: () async => _run(),
                  onExport: _export,
                  onTable: def.choices.any((c) => c.param == 'return_table')
                      ? (t) {
                          _choices['return_table'] = t;
                          _run();
                        }
                      : null,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Tally / Miracle options (APP-RPT-10): same switches as the web report page.
class _StatementOptionsSheet extends StatefulWidget {
  const _StatementOptionsSheet({required this.initial, required this.balanceSheet, required this.summary});
  final StatementOptions initial;
  final bool balanceSheet;
  final bool summary;

  @override
  State<_StatementOptionsSheet> createState() => _StatementOptionsSheetState();
}

class _StatementOptionsSheetState extends State<_StatementOptionsSheet> {
  late StatementOptions o = widget.initial;

  Widget _segment(String label, String value, Map<String, String> options, StatementOptions Function(String) set) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [for (final e in options.entries) ButtonSegment(value: e.key, label: Text(e.value))],
              selected: {value},
              onSelectionChanged: (s) => setState(() => o = set(s.first)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${o.miracle ? 'Amount-first' : 'Standard'} T-format options',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (!widget.summary)
              _segment('View', o.detail, const {
                'detailed': 'Detailed',
                'condensed': 'Condensed',
              }, (v) => o.copyWith(detail: v)),
            _segment('Layout', o.layout, const {
              'horizontal': 'Horizontal (T)',
              'vertical': 'Vertical',
            }, (v) => o.copyWith(layout: v)),
            _segment('Amounts in', o.scale, StatementOptions.scales, (v) => o.copyWith(scale: v)),
            if (!o.miracle && o.detail == 'detailed' && !widget.summary)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Expand all levels'),
                value: o.expand,
                onChanged: (v) => setState(() => o = o.copyWith(expand: v)),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show percentages'),
              value: o.percent,
              onChanged: (v) => setState(() => o = o.copyWith(percent: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show zero balances'),
              value: o.showZero,
              onChanged: (v) => setState(() => o = o.copyWith(showZero: v)),
            ),
            if (!widget.balanceSheet)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show gross profit (trading)'),
                value: o.grossProfit,
                onChanged: (v) => setState(() => o = o.copyWith(grossProfit: v)),
              ),
            if (o.miracle)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Transfer profit to capital'),
                value: o.profitToCapital,
                onChanged: (v) => setState(() => o = o.copyWith(profitToCapital: v)),
              ),
            const SizedBox(height: 8),
            FilledButton(onPressed: () => Navigator.pop(context, o), child: const Text('Apply')),
          ],
        ),
      ),
    );
  }
}

class _ExportOption extends StatelessWidget {
  const _ExportOption({
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
    this.icon,
  });
  final Color color;
  final String? badge;
  final IconData? icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: .4)),
      ),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
          child: icon != null
              ? Icon(icon, color: Colors.white, size: 20)
              : Text(
                  badge ?? '',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11),
                ),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
      ),
    ),
  );
}

/// Period picker: presets, from/to, apply.
class _PeriodSheet extends StatefulWidget {
  const _PeriodSheet({required this.from, required this.to, required this.fyStart, required this.fyEnd});
  final DateTime from;
  final DateTime to;
  final DateTime fyStart;
  final DateTime fyEnd;

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  late DateTime _from = widget.from;
  late DateTime _to = widget.to;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final active = activePreset(_from, _to, now, widget.fyStart, widget.fyEnd);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Period', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in kPeriodPresets)
                  ChoiceChip(
                    label: Text(p.$2),
                    selected: active == p.$1,
                    onSelected: (_) => setState(() {
                      final (f, t) = presetRange(p.$1, now, widget.fyStart, widget.fyEnd);
                      _from = f;
                      _to = t;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: DateField(label: 'From', value: _from, onChanged: (d) => setState(() => _from = d ?? _from)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DateField(label: 'To', value: _to, onChanged: (d) => setState(() => _to = d ?? _to)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _to.isBefore(_from) ? null : () => Navigator.pop(context, (_from, _to)),
                child: Text(_to.isBefore(_from) ? '"To" is before "From"' : 'Apply'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({
    required this.def,
    required this.result,
    required this.query,
    required this.sort,
    required this.descending,
    required this.onSort,
    required this.onRefresh,
    required this.onExport,
    this.onTable,
  });
  final ReportDef def;
  final ReportResult result;
  final String query;
  final ReportColumn? sort;
  final bool descending;
  final void Function(ReportColumn col, bool desc) onSort;
  final Future<void> Function() onRefresh;
  final Future<void> Function(String format, {bool share}) onExport;

  /// Opens one table of GSTR-1 from its summary.
  final ValueChanged<String>? onTable;

  void _drill(BuildContext context, Map<String, dynamic> row) {
    final table = row.strOrNull('return_table');
    if (table != null && onTable != null) {
      onTable!(table);
      return;
    }
    final vid = row.intOrNull('voucher_id') ?? (_voucherRows.contains(def.key) ? row.intOrNull('id') : null);
    if (vid != null) {
      context.push(
        '/vouchers/${voucherRouteKey(row.strOrNull('voucher_type') ?? row.strOrNull('type') ?? _voucherTypeOf(def.key))}/$vid',
      );
      return;
    }
    final ledgerId =
        row.intOrNull('ledger_id') ??
        row.intOrNull('party_id') ??
        (row.strOrNull('kind') == 'ledger' ? row.intOrNull('id') : null);
    if (ledgerId != null && def.key != 'ledger') {
      final name = row.str('name', row.str('party_name', row.str('party')));
      context.push('/reports/ledger?ledger_id=$ledgerId&ledger_id_name=${Uri.encodeComponent(name)}');
      return;
    }
    final productId = row.intOrNull('product_id');
    if (productId != null) context.push('/products/$productId');
  }

  static const _voucherRows = {
    'sales-register',
    'purchase-register',
    'day-book',
    'voucher-register',
    'journal-register',
    'payment-register',
    'receipt-register',
    'credit-note-register',
    'debit-note-register',
    'eway-bill-register',
    'e-invoice-register',
  };

  static String? _voucherTypeOf(String key) => switch (key) {
    'sales-register' => 'sales',
    'purchase-register' => 'purchase',
    'journal-register' => 'journal',
    'payment-register' => 'payment',
    'receipt-register' => 'receipt',
    'credit-note-register' => 'credit_note',
    'debit-note-register' => 'debit_note',
    _ => null,
  };

  void _showTotals(BuildContext context, List<ReportColumn> cols, Map<String, dynamic> totals) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text('Totals', style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final col in cols)
              if (totals[col.key] != null && totals[col.key] is! Map && totals[col.key] is! List)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(child: Text(col.label)),
                      Text(
                        formatCell(totals[col.key], col.type, totals, col.key),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cols = result.columns;
    final sortable = isSortable(result);
    var rows = searchRows(result.rows, cols, query);
    if (sortable && sort != null) rows = sortRows(rows, sort!, descending: descending);
    final layout = cols.isEmpty ? null : RowLayout.of(cols);
    final tiles = summaryOf(result);
    final totals = result.totals;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final tbWarning =
        def.key == 'trial-balance' && totals.decOrNull('debit') != null && totals.dec('debit') != totals.dec('credit');
    final mainTotal = tiles.firstOrNull;
    final maxMain = layout?.main == null || !sortable
        ? null
        : rows.map((r) => dec(r[layout!.main!.key]).abs()).fold(Decimal.zero, (a, b) => b > a ? b : a);

    final list = <Widget>[
      if (tbWarning) _warning(context),
      if (result.notes.isNotEmpty) _Notes(result.notes),
      if (tiles.isNotEmpty) _SummaryCard(tiles: tiles),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                query.isEmpty
                    ? ['${rows.length} ${rows.length == 1 ? 'row' : 'rows'}', ?result.periodLabel].join(' · ')
                    : '${rows.length} of ${result.rows.length} rows',
                style: theme.textTheme.labelMedium?.copyWith(color: AristoColors.muted, fontWeight: FontWeight.w600),
              ),
            ),
            if (sortable && cols.isNotEmpty)
              PopupMenuButton<ReportColumn>(
                tooltip: 'Sort',
                onSelected: (c) => onSort(c, sort == c ? !descending : c.numeric),
                itemBuilder: (_) => [
                  for (final c in cols)
                    PopupMenuItem(
                      value: c,
                      child: Row(
                        children: [
                          Expanded(child: Text(c.label)),
                          if (sort == c) Icon(descending ? Icons.arrow_downward : Icons.arrow_upward, size: 16),
                        ],
                      ),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Text(
                    'Sort: ${sort?.label ?? 'Default'} ${sort == null ? '' : (descending ? '↓' : '↑')}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];

    Widget content;
    final statement = result.statement;
    if (statement != null) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          if (tiles.isNotEmpty) _SummaryCard(tiles: tiles),
          FinalStatementView(
            statement: statement,
            onLedger: (id, name) =>
                context.push('/reports/ledger?ledger_id=$id&ledger_id_name=${Uri.encodeComponent(name)}'),
          ),
        ],
      );
    } else if (rows.isEmpty) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ...list,
          SizedBox(
            height: 260,
            child: EmptyView(message: query.isEmpty ? 'No entries for this period' : 'Nothing matches your search'),
          ),
        ],
      );
    } else if (wide) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          ...list,
          Card(
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: _WideTable(cols: cols, rows: rows, totals: totals, onTap: (r) => _drill(context, r)),
            ),
          ),
        ],
      );
    } else {
      content = ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 12),
        itemCount: list.length + rows.length,
        itemBuilder: (c, i) {
          if (i < list.length) return list[i];
          final r = rows[i - list.length];
          final depth = r.intOf('_depth');
          final grouped = depth > 0 || r.containsKey('level') || r.containsKey('kind');
          return grouped
              ? _TreeRow(row: r, layout: layout!, onTap: () => _drill(context, r))
              : _RowCard(
                  row: r,
                  layout: layout!,
                  maxMain: maxMain,
                  onTap: () => _drill(context, r),
                  bank: def.key == 'bank-book',
                );
        },
      );
    }

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(onRefresh: onRefresh, child: content),
        ),
        _TotalsBar(
          label: mainTotal == null ? 'TOTAL' : mainTotal.label.toUpperCase(),
          value: mainTotal == null ? '' : tileValue(mainTotal),
          onTap: totals.isEmpty ? null : () => _showTotals(context, cols, totals),
          onPdf: () => onExport('pdf'),
          onExcel: () => onExport('xlsx'),
        ),
      ],
    );
  }

  Widget _warning(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Text('Trial balance does not match (debit ≠ credit). Please contact support.'),
  );
}

/// What the server says about a GST return: bills to correct, or the file it was compared with.
class _Notes extends StatelessWidget {
  const _Notes(this.notes);
  final List<String> notes;

  @override
  Widget build(BuildContext context) => OutlineCard(
    borderColor: AristoColors.orange.withValues(alpha: .6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final n in notes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, size: 16, color: AristoColors.orange),
                const SizedBox(width: 8),
                Expanded(child: Text(n)),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Blue headline card: main figure big, up to three more below.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.tiles});
  final List<SummaryTile> tiles;

  @override
  Widget build(BuildContext context) {
    final main = tiles.first;
    return SummaryCard(
      label: main.label,
      value: tileValue(main),
      sub: main.sub,
      rest: [for (final t in tiles.skip(1).take(3)) (t.label, tileValue(t).replaceFirst('₹ ', ''))],
    );
  }
}

/// One row as a card: title + main amount, details line, other figures, share bar.
class _RowCard extends StatelessWidget {
  const _RowCard({
    required this.row,
    required this.layout,
    required this.maxMain,
    required this.onTap,
    this.bank = false,
  });

  /// Bank Book: shows + and − instead of Dr and Cr, and the bank's own text of the entry.
  final bool bank;
  final Map<String, dynamic> row;
  final RowLayout layout;
  final Decimal? maxMain;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    final main = layout.main;
    final narration = bank ? row.strOrNull('narration') : null;
    final side = !layout.drCr ? '' : (bank ? bankText(row) : drCrText(row));
    final cancelled = isCancelledRow(row);
    final details = [
      for (final c in layout.meta)
        if (formatCell(row[c.key], c.type, row, c.key).isNotEmpty) formatCell(row[c.key], c.type, row, c.key),
    ];
    final numbers = [
      for (final c in layout.numbers)
        if (!isNil(row[c.key], c.type)) (c, formatCell(row[c.key], c.type, row, c.key)),
    ];
    final mainValue = main == null ? null : dec(row[main.key]);
    final share = (maxMain == null || maxMain == Decimal.zero || mainValue == null)
        ? null
        : (mainValue.abs() / maxMain!).toDouble().clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.dividerColor.withValues(alpha: .35)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        formatCell(row[layout.title.key], layout.title.type, row, layout.title.key),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          decoration: cancelled ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    if (side.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        side,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: side.endsWith('Cr') || side.startsWith('+')
                              ? const Color(0xFF15803D)
                              : AristoColors.figure(theme),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                    if (main != null && '${row[main.key] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        main.type == ColType.money
                            ? '₹${formatCell(row[main.key], main.type, row, main.key)}'
                            : formatCell(row[main.key], main.type, row, main.key),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: mainValue != null && mainValue < Decimal.zero
                              ? theme.colorScheme.error
                              : AristoColors.figure(theme),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
                if (details.isNotEmpty || cancelled)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: details.join(' · ')),
                          if (cancelled)
                            TextSpan(
                              text: '${details.isEmpty ? '' : ' · '}Cancelled',
                              style: TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.w600),
                            ),
                        ],
                      ),
                      style: muted,
                    ),
                  ),
                if (narration != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(narration, style: muted, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                if (numbers.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 2,
                      children: [
                        for (final (c, v) in numbers)
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: '${c.label} ', style: muted),
                                TextSpan(
                                  text: v,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                if (share != null) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: share,
                      minHeight: 3,
                      color: AristoColors.orange,
                      backgroundColor: theme.dividerColor.withValues(alpha: .2),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Grouped reports (TB, P&L, BS): compact indented lines, groups in bold.
class _TreeRow extends StatelessWidget {
  const _TreeRow({required this.row, required this.layout, required this.onTap});
  final Map<String, dynamic> row;
  final RowLayout layout;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final depth = row.intOf('_depth');
    final bold =
        depth == 0 ||
        row.boolOf('is_group') ||
        row.boolOf('bold') ||
        const {'group', 'result'}.contains(row.strOrNull('kind'));
    final figures = treeFigures(row, layout);
    final style = theme.textTheme.bodyMedium?.copyWith(fontWeight: bold ? FontWeight.w700 : FontWeight.w400);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.fromLTRB(16.0 + depth * 14, 9, 16, 9),
        decoration: BoxDecoration(
          color: depth == 0 ? theme.colorScheme.primary.withValues(alpha: .05) : null,
          border: Border(bottom: BorderSide(color: theme.dividerColor.withValues(alpha: .25))),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(formatCell(row[layout.title.key], layout.title.type, row, layout.title.key), style: style),
            ),
            for (final f in figures)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(f, style: style?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tablet: a full table with sticky-looking header, stripes and a navy totals row.
class _WideTable extends StatelessWidget {
  const _WideTable({required this.cols, required this.rows, required this.totals, required this.onTap});
  final List<ReportColumn> cols;
  final List<Map<String, dynamic>> rows;
  final Map<String, dynamic> totals;
  final void Function(Map<String, dynamic>) onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const num = [FontFeature.tabularFigures()];
    return DataTable(
      headingRowColor: WidgetStatePropertyAll(theme.colorScheme.primary.withValues(alpha: .07)),
      headingTextStyle: theme.textTheme.labelSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: AristoColors.muted,
        letterSpacing: .4,
      ),
      dataRowMinHeight: 40,
      dataRowMaxHeight: 44,
      showCheckboxColumn: false,
      columns: [for (final c in cols) DataColumn(label: Text(c.label.toUpperCase()), numeric: c.numeric)],
      rows: [
        for (var i = 0; i < rows.length; i++)
          DataRow(
            color: WidgetStatePropertyAll(i.isOdd ? theme.colorScheme.primary.withValues(alpha: .025) : null),
            onSelectChanged: (_) => onTap(rows[i]),
            cells: [
              for (var j = 0; j < cols.length; j++)
                DataCell(
                  Padding(
                    padding: EdgeInsets.only(left: j == 0 ? 14.0 * rows[i].intOf('_depth') : 0),
                    child: Text(
                      isNil(rows[i][cols[j].key], cols[j].type) && cols[j].numeric
                          ? '–'
                          : formatCell(rows[i][cols[j].key], cols[j].type, rows[i], cols[j].key),
                      style: TextStyle(
                        fontFeatures: num,
                        color: isNil(rows[i][cols[j].key], cols[j].type) && cols[j].numeric
                            ? AristoColors.muted.withValues(alpha: .5)
                            : null,
                        fontWeight:
                            rows[i].boolOf('is_group') ||
                                rows[i].boolOf('bold') ||
                                (j == cols.length - 1 && cols[j].numeric)
                            ? FontWeight.w700
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        if (totals.isNotEmpty)
          DataRow(
            color: WidgetStatePropertyAll(AristoColors.totalBar(theme)),
            cells: [
              for (var j = 0; j < cols.length; j++)
                DataCell(
                  Text(
                    j == 0 ? 'Total' : formatCell(totals[cols[j].key], cols[j].type, totals, cols[j].key),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white, fontFeatures: num),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Always-visible bottom bar: main total (tap for all totals) + PDF / Excel.
class _TotalsBar extends StatelessWidget {
  const _TotalsBar({
    required this.label,
    required this.value,
    required this.onTap,
    required this.onPdf,
    required this.onExcel,
  });
  final String label;
  final String value;
  final VoidCallback? onTap;
  final VoidCallback onPdf;
  final VoidCallback onExcel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.dividerColor.withValues(alpha: .4))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onTap,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AristoColors.muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (onTap != null) const Icon(Icons.expand_less, size: 14, color: AristoColors.muted),
                        ],
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          value,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.brightness == Brightness.dark ? theme.colorScheme.primary : AristoColors.navy,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              OutlinedButton(onPressed: onPdf, child: const Text('PDF')),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: onExcel,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
                child: const Text('Excel'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
