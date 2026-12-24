import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/context/app_context.dart';
import '../../../core/files/pick_file.dart';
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

/// Sales list menu → "Import sales (XML)" (APP-IMP-02, web T-217): pick an XML export of sales vouchers
/// (Tally's layout), check the preview of every bill, then import the ready ones.
class SalesXmlImportScreen extends ConsumerStatefulWidget {
  const SalesXmlImportScreen({super.key});
  @override
  ConsumerState<SalesXmlImportScreen> createState() => _SalesXmlImportScreenState();
}

class _SalesXmlImportScreenState extends ConsumerState<SalesXmlImportScreen> {
  String _mode = 'valid_only';
  Map<String, dynamic>? _import;
  bool _busy = false;

  static Map<String, dynamic> _flatten(Map<String, dynamic> d) => {...d, ...?d.mapOrNull('summary')};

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
            fields: {'type': 'sales_xml', 'mode': _mode},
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
          .postData(ref.read(companyScopeProvider).path('/imports/$id/commit'), data: {'mode': _mode}),
    );
    if (result != null && mounted) {
      final flat = _flatten(result);
      setState(() => _import = {..._import!, ...flat, 'status': result.str('status', 'committed')});
      showSnack(context, salesImportResultLine(flat), error: (flat.intOrNull('created') ?? 0) == 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final imp = _import;
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Import sales (XML)'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          CardSection(
            'Sales XML file',
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            children: [
              const Text(
                'Export sales vouchers from your accounting software as XML (Data Interchange). '
                'Tally exports work as they are. You see every bill before anything is saved.',
              ),
              RadioGroup<String>(
                groupValue: _mode,
                onChanged: (v) => setState(() => _mode = v ?? _mode),
                child: const Column(
                  children: [
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: 'valid_only',
                      title: Text('Import the good bills, skip the rest'),
                    ),
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: 'all_or_nothing',
                      title: Text('Import nothing if any bill has a problem'),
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
          if (imp != null) SalesXmlPreview(import: imp, onImport: imp.str('status') == 'validated' ? _commit : null),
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
