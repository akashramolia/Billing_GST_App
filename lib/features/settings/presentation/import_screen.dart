import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/context/app_context.dart';
import '../../../core/files/file_service.dart';
import '../../../core/files/pick_file.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';

const _importTypes = [
  ('clients', 'Clients'),
  ('suppliers', 'Suppliers'),
  ('products', 'Products'),
  ('ledgers', 'Ledgers with opening balances'),
];

/// "Imported: 3 new, 1 updated, 2 skipped" from a commit result.
String importResultLine(Map<String, dynamic> r) =>
    'Imported: ${r.intOrNull('created') ?? 0} new, ${r.intOrNull('updated') ?? 0} updated, '
    '${r.intOrNull('skipped') ?? 0} skipped';

/// "6 of these names are already in your list and 2 are new." above the import choice.
String existingChoiceLine(int existing, int newRows) =>
    '$existing of these names ${existing == 1 ? 'is' : 'are'} already in your list'
    '${newRows > 0 ? ' and $newRows ${newRows == 1 ? 'is' : 'are'} new' : ''}. '
    'Choose what to do with the existing ${existing == 1 ? 'one' : 'ones'}:';

/// Excel import with template download, preview and commit (APP-IMP-01).
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});
  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  String _type = 'clients';
  String _mode = 'valid_only';
  String _existing = 'skip';
  Map<String, dynamic>? _import;
  bool _busy = false;

  Future<void> _downloadTemplate() async {
    final file = await runWithProgress(
      context,
      () => ref.read(fileServiceProvider).download('/import-templates/$_type', 'Aristo_${_type}_template.xlsx'),
    );
    if (file != null && mounted) await ref.read(fileServiceProvider).share(file, subject: 'Import template');
  }

  Future<void> _upload() async {
    final file = await pickLocalFile(['xlsx']);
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
      final scope = ref.read(companyScopeProvider);
      final created = await ref
          .read(apiClientProvider)
          .upload(
            scope.path('/imports'),
            'file',
            file,
            fields: {'type': _type, 'mode': _mode, 'on_existing': _existing},
          );
      if (mounted) setState(() => _import = _flatten(created));
      if (_pending(created.strOrNull('status'))) await _poll(created.intOf('id'));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _poll(int id) async {
    final api = ref.read(apiClientProvider);
    for (var i = 0; i < 40; i++) {
      final data = await api.getData(ref.read(companyScopeProvider).path('/imports/$id'));
      if (!mounted) return;
      setState(() => _import = _flatten(data));
      if (!_pending(data.strOrNull('status'))) return;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  static bool _pending(String? s) => s == 'queued' || s == 'processing' || s == 'pending';

  /// Lifts `summary` {total, valid, invalid, existing, preview} to the top level.
  static Map<String, dynamic> _flatten(Map<String, dynamic> d) => {...d, ...?d.mapOrNull('summary')};

  Future<void> _commit([String? onExisting]) async {
    final id = _import?.intOf('id');
    if (id == null) return;
    if (onExisting != null) setState(() => _existing = onExisting);
    // Send the choices on screen now, so changing "If a record with the same name exists" after
    // uploading is used (Akash 21-22 Dec).
    final result = await runWithProgress(
      context,
      () => ref
          .read(apiClientProvider)
          .postData(
            ref.read(companyScopeProvider).path('/imports/$id/commit'),
            data: {'mode': _mode, 'on_existing': _existing},
          ),
    );
    if (result != null && mounted) {
      final flat = _flatten(result);
      setState(() => _import = {..._import!, ...flat, 'status': result.str('status', 'committed')});
      final done = importResultLine(flat);
      showSnack(context, done, error: (flat.intOrNull('created') ?? 0) + (flat.intOrNull('updated') ?? 0) == 0);
    }
  }

  /// "3. Import", or, when some names already exist, a choice right here (Akash 22 Dec).
  List<Widget> _commitButtons(Map<String, dynamic> imp) {
    final existing = imp.intOrNull('existing') ?? 0;
    final newRows = ((imp.intOrNull('valid') ?? 0) - existing).clamp(0, 1 << 30);
    if (existing == 0) {
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: FilledButton(onPressed: _commit, child: const Text('3. Import')),
        ),
      ];
    }
    return [
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: Text(existingChoiceLine(existing, newRows))),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: FilledButton(onPressed: () => _commit('update'), child: Text('Import and update $existing existing')),
      ),
      if (newRows > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: OutlinedButton(onPressed: () => _commit('skip'), child: Text('Import $newRows new only')),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final imp = _import;
    final errors = imp?.listOfMaps('errors') ?? const [];
    final status = imp?.str('status');
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Import from Excel'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          CardSection(
            'What to import',
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            children: [
              AppDropdown<String>(
                label: 'What to import',
                value: _type,
                items: [for (final t in _importTypes) t.$1],
                itemLabel: (k) => _importTypes.firstWhere((t) => t.$1 == k).$2,
                onChanged: (v) => setState(() {
                  _type = v ?? _type;
                  _import = null;
                }),
              ),
              AppDropdown<String>(
                label: 'If a record with the same name exists',
                value: _existing,
                items: const ['skip', 'update'],
                itemLabel: (v) => v == 'skip' ? 'Skip it' : 'Update it',
                onChanged: (v) => setState(() => _existing = v ?? _existing),
              ),
              RadioGroup<String>(
                groupValue: _mode,
                onChanged: (v) => setState(() => _mode = v ?? _mode),
                child: const Column(
                  children: [
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: 'valid_only',
                      title: Text('Import valid rows only'),
                    ),
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: 'all_or_nothing',
                      title: Text('All or nothing (stop if any row has an error)'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.download),
                    label: const Text('1. Get template'),
                    onPressed: _downloadTemplate,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.upload_file),
                    label: const Text('2. Upload file'),
                    onPressed: _busy ? null : _upload,
                  ),
                ),
              ],
            ),
          ),
          if (_busy) const Padding(padding: EdgeInsets.all(24), child: LoadingView()),
          if (imp != null) ...[
            InfoSection(
              'Preview',
              color: Accents.green,
              rows: [
                ('Status', status),
                ('Rows', '${imp.intOf('total')}'),
                ('Valid', '${imp.intOf('valid')}'),
                if (imp.intOrNull('existing') != null) ('Already exist', '${imp.intOf('existing')}'),
                ('With errors', '${errors.isEmpty ? imp.intOf('invalid') : errors.length}'),
                if (imp.intOrNull('created') != null) ('New', '${imp.intOf('created')}'),
                if (imp.intOrNull('updated') != null) ('Updated', '${imp.intOf('updated')}'),
                if (imp.intOrNull('skipped') != null) ('Skipped', '${imp.intOf('skipped')}'),
              ],
            ),
            if (status == null || status == 'parsed' || status == 'ready' || status == 'validated')
              ..._commitButtons(imp),
          ],
        ],
      ),
    );
  }
}
