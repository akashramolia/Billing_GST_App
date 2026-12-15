import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/context/app_context.dart';
import '../../../core/files/file_service.dart';
import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/search_picker.dart';
import '../../../core/widgets/states.dart';
import '../../company/presentation/company_screens.dart';
import '../../masters/data/master_repositories.dart';
import '../../masters/data/models.dart';
import '../../masters/presentation/pickers.dart';
import '../../masters/presentation/statement_view.dart';
import '../../vouchers/presentation/pdf_view_screen.dart';
import '../data/report_catalog.dart';
import '../data/report_repository.dart';

/// Reports menu (APP-RPT-02).
class ReportsMenuScreen extends StatelessWidget {
  const ReportsMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sections = <String, List<ReportDef>>{};
    for (final r in kReports) {
      sections.putIfAbsent(r.section, () => []).add(r);
    }
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Reports'),
      body: ListView(
        children: [
          for (final s in sections.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                s.key,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary),
              ),
            ),
            for (final r in s.value)
              ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: Text(r.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/reports/${r.key}'),
              ),
          ],
        ],
      ),
    );
  }
}

/// Generic report viewer: filters → table → totals → PDF/XLSX export (APP-RPT-01).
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
  final Map<ReportFilter, (int, String)> _picked = {};
  Future<ReportResult>? _future;

  ReportDef get def => widget.def;

  static const _filterParam = {
    ReportFilter.party: 'party_id',
    ReportFilter.customer: 'party_id',
    ReportFilter.supplier: 'party_id',
    ReportFilter.product: 'product_id',
    ReportFilter.category: 'category_id',
    ReportFilter.ledger: 'ledger_id',
    ReportFilter.group: 'group_id',
    ReportFilter.cashBank: 'ledger_id',
  };

  @override
  void initState() {
    super.initState();
    final fy = ref.read(companyScopeProvider).fy;
    final now = DateTime.now();
    _from = fy.startDate;
    _to = fy.contains(now) ? DateTime(now.year, now.month, now.day) : fy.endDate;
    _asOn = _to;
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
    if (_groupBy != null) 'group_by': _groupBy,
    if (_tab != null) 'side': _tab,
    if (_monthly) 'monthly': 1,
    for (final e in _picked.entries) _filterParam[e.key]!: e.value.$1,
  };

  void _run() {
    setState(() => _future = ref.read(reportRepositoryProvider).run(def, _params));
  }

  Future<void> _export(String format) async {
    final file = await runWithProgress(context, () => ref.read(reportRepositoryProvider).export(def, _params, format));
    if (file == null || !mounted) return;
    if (format == 'pdf') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfViewScreen(file: file, title: def.title),
        ),
      );
    } else {
      await ref.read(fileServiceProvider).share(file, subject: def.title);
    }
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
      case ReportFilter.cashBank:
        final list = await ref.read(cashBankLedgersProvider.future);
        if (!mounted) return;
        final l = await showSearchPicker<Ledger>(
          context,
          title: 'Select bank / cash',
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
    ReportFilter.cashBank => 'Bank',
    ReportFilter.product => 'Product',
    ReportFilter.category => 'Category',
    ReportFilter.group => 'Group',
    _ => '',
  };

  void _preset(String p) {
    final fy = ref.read(companyScopeProvider).fy;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (p) {
      case 'today':
        _from = today;
        _to = today;
      case 'month':
        _from = DateTime(now.year, now.month, 1);
        _to = today;
      case 'last_month':
        _from = DateTime(now.year, now.month - 1, 1);
        _to = DateTime(now.year, now.month, 0);
      case 'fy':
        _from = fy.startDate;
        _to = fy.endDate;
    }
    _run();
  }

  @override
  Widget build(BuildContext context) {
    final chipFilters = def.filters.where((f) => f != ReportFilter.dateRange && f != ReportFilter.asOn).toList();
    return Scaffold(
      appBar: CompanyAppBar(
        title: def.title,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.download),
            tooltip: 'Export',
            onSelected: _export,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
              PopupMenuItem(value: 'xlsx', child: Text('Export Excel (XLSX)')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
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
          if (def.filters.contains(ReportFilter.dateRange))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: DateField(
                      label: 'From',
                      value: _from,
                      onChanged: (d) {
                        _from = d;
                        _run();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DateField(
                      label: 'To',
                      value: _to,
                      onChanged: (d) {
                        _to = d;
                        _run();
                      },
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.date_range),
                    onSelected: _preset,
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'today', child: Text('Today')),
                      PopupMenuItem(value: 'month', child: Text('This month')),
                      PopupMenuItem(value: 'last_month', child: Text('Last month')),
                      PopupMenuItem(value: 'fy', child: Text('This financial year')),
                    ],
                  ),
                ],
              ),
            ),
          if (def.filters.contains(ReportFilter.asOn))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DateField(
                label: 'As on',
                value: _asOn,
                onChanged: (d) {
                  _asOn = d;
                  _run();
                },
              ),
            ),
          if (chipFilters.isNotEmpty || def.groupBy.isNotEmpty || def.filters.contains(ReportFilter.dateRange))
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final g in def.groupBy)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(g.$2),
                        selected: _groupBy == g.$1,
                        onSelected: (_) {
                          _groupBy = g.$1;
                          _run();
                        },
                      ),
                    ),
                  if (def.groupBy.isEmpty && def.filters.contains(ReportFilter.dateRange))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: const Text('Monthly summary'),
                        selected: _monthly,
                        onSelected: (v) {
                          _monthly = v;
                          _run();
                        },
                      ),
                    ),
                  for (final f in chipFilters)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _picked[f] == null
                          ? ActionChip(
                              avatar: const Icon(Icons.add, size: 16),
                              label: Text(_filterLabel(f)),
                              onPressed: () => _pickFilter(f),
                            )
                          : InputChip(
                              label: Text('${_filterLabel(f)}: ${_picked[f]!.$2}'),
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
          const Divider(height: 1),
          Expanded(
            child: FutureBuilder<ReportResult>(
              future: _future,
              builder: (c, snap) {
                if (snap.hasError) return ErrorView(error: snap.error!, onRetry: _run);
                if (snap.connectionState != ConnectionState.done || !snap.hasData) return const LoadingView();
                return _ReportTable(def: def, result: snap.data!, onRefresh: () async => _run());
              },
            ),
          ),
        ],
      ),
    );
  }
}

String formatCell(Object? v, ColType type, [Map<String, dynamic>? row, String? key]) {
  if (v == null || '$v'.isEmpty) return '';
  switch (type) {
    case ColType.money:
      return formatInr(dec(v), symbol: false);
    case ColType.qty:
      return formatQty(dec(v));
    case ColType.pct:
      return formatPct(dec(v));
    case ColType.int:
      return '$v';
    case ColType.date:
      return displayDate(DateTime.tryParse('$v'));
    case ColType.drcr:
      if (v is Map) {
        final m = v.cast<String, dynamic>();
        return '${formatInr(m.dec('amount'), symbol: false)} ${m.str('type', 'dr').toUpperCase() == 'DR' ? 'Dr' : 'Cr'}';
      }
      final d = dec(v);
      final side = row?.strOrNull('${key}_type');
      return '${formatInr(d.abs(), symbol: false)} ${side != null ? (side.toLowerCase() == 'dr' ? 'Dr' : 'Cr') : (d >= Decimal.zero ? 'Dr' : 'Cr')}';
    case ColType.text:
      return v is Map ? (v['name'] ?? '').toString() : '$v';
  }
}

class _ReportTable extends StatelessWidget {
  const _ReportTable({required this.def, required this.result, required this.onRefresh});
  final ReportDef def;
  final ReportResult result;
  final Future<void> Function() onRefresh;

  void _drill(BuildContext context, Map<String, dynamic> row) {
    final vid = row.intOrNull('voucher_id');
    if (vid != null) {
      context.push('/vouchers/${voucherRouteKey(row.strOrNull('voucher_type') ?? row.strOrNull('type'))}/$vid');
      return;
    }
    final ledgerId = row.intOrNull('ledger_id') ?? row.intOrNull('party_id');
    if (ledgerId != null) {
      context.push(
        '/reports/ledger?ledger_id=$ledgerId&ledger_id_name=${Uri.encodeComponent(row.str('name', row.str('party_name')))}',
      );
      return;
    }
    final productId = row.intOrNull('product_id');
    if (productId != null) context.push('/products/$productId');
  }

  @override
  Widget build(BuildContext context) {
    final cols = result.columns;
    if (result.rows.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: const [SizedBox(height: 300, child: EmptyView(message: 'No data for these filters'))],
        ),
      );
    }
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final theme = Theme.of(context);
    final totalsRow = result.totals.isEmpty ? null : result.totals;
    final tbWarning =
        def.key == 'trial-balance' &&
        totalsRow != null &&
        totalsRow.decOrNull('debit') != null &&
        totalsRow.dec('debit') != totalsRow.dec('credit');

    if (wide) {
      return Column(
        children: [
          if (tbWarning) _warning(context),
          Expanded(
            child: RefreshIndicator(
              onRefresh: onRefresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStatePropertyAll(theme.colorScheme.surfaceContainerHighest),
                    columns: [for (final c in cols) DataColumn(label: Text(c.label), numeric: c.numeric)],
                    rows: [
                      for (final r in result.rows)
                        DataRow(
                          onSelectChanged: (_) => _drill(context, r),
                          cells: [
                            for (var i = 0; i < cols.length; i++)
                              DataCell(
                                Padding(
                                  padding: EdgeInsets.only(left: i == 0 ? 12.0 * r.intOf('_depth') : 0),
                                  child: Text(
                                    formatCell(r[cols[i].key], cols[i].type, r, cols[i].key),
                                    style: r.boolOf('is_group') || r.boolOf('bold')
                                        ? const TextStyle(fontWeight: FontWeight.bold)
                                        : null,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      if (totalsRow != null)
                        DataRow(
                          color: WidgetStatePropertyAll(theme.colorScheme.secondaryContainer),
                          cells: [
                            for (var i = 0; i < cols.length; i++)
                              DataCell(
                                Text(
                                  i == 0
                                      ? 'Total'
                                      : formatCell(totalsRow[cols[i].key], cols[i].type, totalsRow, cols[i].key),
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    // Phone: one card per row; first column is the title, numbers below.
    final title = cols.first;
    final rest = cols.skip(1).toList();
    return Column(
      children: [
        if (tbWarning) _warning(context),
        Expanded(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView.separated(
              itemCount: result.rows.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (c, i) {
                final r = result.rows[i];
                final depth = r.intOf('_depth');
                return InkWell(
                  onTap: () => _drill(context, r),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16.0 + depth * 12, 8, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatCell(r[title.key], title.type, r, title.key),
                          style: TextStyle(fontWeight: depth == 0 ? FontWeight.w600 : null),
                        ),
                        Wrap(
                          spacing: 16,
                          runSpacing: 2,
                          children: [
                            for (final col in rest)
                              if (formatCell(r[col.key], col.type, r, col.key).isNotEmpty)
                                Text(
                                  '${col.label}: ${formatCell(r[col.key], col.type, r, col.key)}',
                                  style: theme.textTheme.bodySmall,
                                ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (totalsRow != null)
          Container(
            width: double.infinity,
            color: theme.colorScheme.secondaryContainer,
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                const Text('Total', style: TextStyle(fontWeight: FontWeight.bold)),
                for (final col in rest)
                  if (totalsRow[col.key] != null)
                    Text(
                      '${col.label}: ${formatCell(totalsRow[col.key], col.type, totalsRow, col.key)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _warning(BuildContext context) => MaterialBanner(
    content: const Text('Trial balance does not match (debit ≠ credit). Please contact support.'),
    backgroundColor: Theme.of(context).colorScheme.errorContainer,
    actions: const [SizedBox.shrink()],
  );
}
