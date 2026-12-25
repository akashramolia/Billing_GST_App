import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/context/app_context.dart';
import '../../../core/files/pick_file.dart';
import '../../../core/money/money.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';

/// "Imported 12 bills. 1 skipped (1 already in your books)." from a commit result (same words as the web).
String salesImportResultLine(Map<String, dynamic> s) {
  final created = s.intOrNull('created') ?? 0;
  final skipped = s.intOrNull('skipped') ?? 0;
  final already = s.intOrNull('already_in_books') ?? 0;
  var line = 'Imported $created ${created == 1 ? 'bill' : 'bills'}.';
  if (skipped > 0) line += ' $skipped skipped${already > 0 ? ' ($already already in your books)' : ''}.';
  return line;
}

/// "Imported 40 entries, 5 new ledgers and 1 new item. 3 already in your books. 2 skipped." (same words as the web).
String booksImportResultLine(Map<String, dynamic> s) {
  String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
  final entries = s
      .listOfMaps('kinds')
      .where((k) => !_isMaster(k.str('kind')))
      .fold(0, (sum, k) => sum + (k.intOrNull('ready') ?? 0));
  final already = s.intOrNull('existing') ?? 0;
  final skipped = (s.intOrNull('invalid') ?? 0) + (s.intOrNull('left_out') ?? 0);
  return 'Imported ${count(entries, 'entry', 'entries')}, '
      '${count(_names(s, 'new_ledgers').length, 'new ledger', 'new ledgers')} and '
      '${count(_names(s, 'new_products').length, 'new item', 'new items')}.'
      '${already > 0 ? ' $already already in your books.' : ''}${skipped > 0 ? ' $skipped skipped.' : ''}';
}

bool _isMaster(String kind) => kind == 'Ledger' || kind == 'Item';

List<String> _names(Map<String, dynamic> s, String key) => (s[key] as List?)?.cast<String>() ?? const [];

/// Tools → "Import XML" (APP-IMP-04, web T-272) and Sales list menu → "Import sales (XML)" (APP-IMP-02, web T-217):
/// pick an XML export (Tally's layout), check the preview, then import what is ready.
class SalesXmlImportScreen extends ConsumerStatefulWidget {
  const SalesXmlImportScreen({super.key, this.salesOnly = false});

  /// Starts on "Sales bills only".
  final bool salesOnly;
  @override
  ConsumerState<SalesXmlImportScreen> createState() => _SalesXmlImportScreenState();
}

class _SalesXmlImportScreenState extends ConsumerState<SalesXmlImportScreen> {
  late bool _all = !widget.salesOnly;
  bool _openings = true;
  String _mode = 'valid_only';
  Map<String, dynamic>? _import;
  bool _busy = false;

  static Map<String, dynamic> _flatten(Map<String, dynamic> d) => {...d, ...?d.mapOrNull('summary')};

  /// The file has to be checked again when what to import changes.
  void _choose(VoidCallback change) {
    if (_busy) return;
    setState(() {
      change();
      _import = null;
    });
  }

  Future<void> _upload() async {
    final file = await pickLocalFile(['xml']);
    if (file == null || !mounted) return;
    if (await file.length() > 10 * 1024 * 1024) {
      if (mounted) showSnack(context, 'File must be 10 MB or smaller', error: true);
      return;
    }
    setState(() {
      _busy = true;
      _import = null;
    });
    try {
      final created = await ref
          .read(apiClientProvider)
          .upload(
            ref.read(companyScopeProvider).path('/imports'),
            'file',
            file,
            fields: {'type': _all ? 'books_xml' : 'sales_xml', 'mode': _mode, if (_all) 'openings': _openings ? 1 : 0},
            receiveTimeout: kLongRequest,
          );
      if (mounted) setState(() => _import = _flatten(created));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _commit() async {
    final id = _import?.intOf('id');
    if (id == null) return;
    final result = await runWithProgress(
      context,
      () => ref
          .read(apiClientProvider)
          .postLong(ref.read(companyScopeProvider).path('/imports/$id/commit'), data: {'mode': _mode}),
    );
    if (result != null && mounted) {
      final flat = _flatten(result);
      setState(() => _import = {..._import!, ...flat, 'status': result.str('status', 'committed')});
      showSnack(
        context,
        _all ? booksImportResultLine(flat) : salesImportResultLine(flat),
        error: (flat.intOrNull('created') ?? 0) == 0,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final imp = _import;
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Import XML'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          CardSection(
            'XML file',
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            children: [
              const Text(
                'Export from your accounting software as XML (Data Interchange). '
                'Tally exports work as they are. You see what is in the file before anything is saved.',
              ),
              RadioGroup<bool>(
                groupValue: _all,
                onChanged: (v) => _choose(() => _all = v ?? _all),
                child: const Column(
                  children: [
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: true,
                      title: Text('Everything in the file'),
                      subtitle: Text('Ledgers, items and every kind of entry'),
                    ),
                    RadioListTile(contentPadding: EdgeInsets.zero, value: false, title: Text('Sales bills only')),
                  ],
                ),
              ),
              if (_all)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _openings,
                  onChanged: (v) => _choose(() => _openings = v ?? _openings),
                  title: const Text('Bring opening balances and opening stock'),
                  subtitle: const Text('Only where you have none here yet'),
                ),
              const Divider(),
              RadioGroup<String>(
                groupValue: _mode,
                onChanged: (v) => setState(() => _mode = v ?? _mode),
                child: const Column(
                  children: [
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: 'valid_only',
                      title: Text('Import the good ones, skip the rest'),
                    ),
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: 'all_or_nothing',
                      title: Text('Import nothing if anything has a problem'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: FilledButton.icon(
              icon: const Icon(Icons.upload_file),
              label: Text(imp == null ? 'Choose XML file' : 'Choose another file'),
              onPressed: _busy ? null : _upload,
            ),
          ),
          if (_busy) const Padding(padding: EdgeInsets.all(24), child: LoadingView()),
          if (imp != null)
            _all
                ? BooksXmlPreview(import: imp, onImport: imp.str('status') == 'validated' ? _commit : null)
                : SalesXmlPreview(import: imp, onImport: imp.str('status') == 'validated' ? _commit : null),
        ],
      ),
    );
  }
}

/// The checked file: counts, new clients/products, one card per bill and the Import button.
class SalesXmlPreview extends StatelessWidget {
  const SalesXmlPreview({super.key, required this.import, this.onImport});
  final Map<String, dynamic> import;
  final VoidCallback? onImport;

  @override
  Widget build(BuildContext context) {
    final rows = import.listOfMaps('preview');
    final newClients = (import['new_clients'] as List?)?.cast<String>() ?? const [];
    final newProducts = (import['new_products'] as List?)?.cast<String>() ?? const [];
    final ready = import.intOrNull('valid') ?? 0;
    final committed = import.str('status') == 'committed';
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoSection(
          'Preview',
          color: Accents.green,
          rows: [
            ('Bills', '${import.intOrNull('total') ?? 0}'),
            ('Ready', '$ready'),
            ('With problems', '${import.intOrNull('invalid') ?? 0}'),
            ('Already in your books', '${import.intOrNull('existing') ?? 0}'),
            if (newClients.isNotEmpty) ('New clients', '${newClients.length}: ${newClients.join(', ')}'),
            if (newProducts.isNotEmpty) ('New products', '${newProducts.length}: ${newProducts.join(', ')}'),
          ],
        ),
        if (committed)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(salesImportResultLine(import), style: const TextStyle(fontWeight: FontWeight.w600)),
          )
        else if (onImport != null && ready > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: FilledButton(onPressed: onImport, child: Text('Import $ready ${ready == 1 ? 'bill' : 'bills'}')),
          )
        else if (!committed && ready == 0)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text('No bill in this file can be imported. See the notes below.'),
          ),
        CardSection(
          'Bills',
          count: rows.length,
          children: [
            for (final r in rows)
              ListTile(
                dense: true,
                title: Text('${r.str('number')} · ${r.str('party')}${r.str('party_status') == 'new' ? ' (new)' : ''}'),
                subtitle: Text(
                  [
                    '${r.str('date')} · ${r.intOrNull('items') ?? 0} items · ${r.str('status')}',
                    if (r.str('file_total') != r.str('total') && r.str('total').isNotEmpty)
                      'Total in file ${r.str('file_total')}, here ${r.str('total')}',
                    if (r.str('notes').isNotEmpty) r.str('notes'),
                  ].join('\n'),
                  style: TextStyle(
                    color: r['existing'] == true ? scheme.onSurfaceVariant : (r['ok'] == true ? null : scheme.error),
                  ),
                ),
                trailing: Text(r.str('total').isNotEmpty ? r.str('total') : r.str('file_total')),
              ),
          ],
        ),
      ],
    );
  }
}

/// The checked file with everything in it: counts per kind with a total, new masters, one line per entry (APP-IMP-04).
class BooksXmlPreview extends StatelessWidget {
  const BooksXmlPreview({super.key, required this.import, this.onImport});
  final Map<String, dynamic> import;
  final VoidCallback? onImport;

  @override
  Widget build(BuildContext context) {
    final rows = import.listOfMaps('preview');
    final kinds = import.listOfMaps('kinds');
    final ledgers = _names(import, 'new_ledgers');
    final items = _names(import, 'new_products');
    final ready = import.intOrNull('valid') ?? 0;
    final total = import.intOrNull('total') ?? 0;
    final committed = import.str('status') == 'committed';
    final scheme = Theme.of(context).colorScheme;
    String some(List<String> names) =>
        '${names.length}: ${names.take(20).join(', ')}${names.length > 20 ? ' and more' : ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoSection(
          'Preview',
          color: Accents.green,
          rows: [
            ('Ready', '$ready'),
            ('With problems', '${import.intOrNull('invalid') ?? 0}'),
            ('Already in your books', '${import.intOrNull('existing') ?? 0}'),
            ('Left out', '${import.intOrNull('left_out') ?? 0}'),
            if (ledgers.isNotEmpty) ('New ledgers', some(ledgers)),
            if (items.isNotEmpty) ('New items', some(items)),
            if ((import.intOrNull('openings_in_file') ?? 0) > 0)
              ('Opening balances in the file', '${import.intOrNull('openings_in_file')}'),
          ],
        ),
        InfoSection(
          'Ready to import',
          rows: [
            for (final k in kinds)
              (
                k.str('kind'),
                '${k.intOrNull('ready') ?? 0} of ${k.intOrNull('total') ?? 0}'
                    '${_isMaster(k.str('kind')) ? '' : ' · ${formatInr(k.dec('amount'))}'}',
              ),
            ('Total', '$ready of $total · ${formatInr(import.dec('amount'))}'),
          ],
        ),
        if (committed)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(booksImportResultLine(import), style: const TextStyle(fontWeight: FontWeight.w600)),
          )
        else if (onImport != null && ready > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: FilledButton(onPressed: onImport, child: const Text('Import what is ready')),
          )
        else if (ready == 0)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text('Nothing new in this file can be imported. See the notes below.'),
          ),
        CardSection(
          'In the file',
          count: total,
          children: [
            if (rows.length < total)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text('Showing ${rows.length}, those with problems first.'),
              ),
            for (final r in rows)
              ListTile(
                dense: true,
                title: Text([r.str('kind'), r.str('number')].where((t) => t.isNotEmpty).join(' · ')),
                subtitle: Text(
                  [
                    [r.str('date'), r.str('party')].where((t) => t.isNotEmpty).join(' · '),
                    [r.str('status'), r.str('notes')].where((t) => t.isNotEmpty).join(': '),
                  ].where((t) => t.isNotEmpty).join('\n'),
                  style: TextStyle(
                    color: switch (r.str('status')) {
                      'Has problems' => scheme.error,
                      'Ready' => null,
                      _ => scheme.onSurfaceVariant,
                    },
                  ),
                ),
                trailing: r['total'] == null ? null : Text(formatInr(r.dec('total'))),
              ),
          ],
        ),
      ],
    );
  }
}
