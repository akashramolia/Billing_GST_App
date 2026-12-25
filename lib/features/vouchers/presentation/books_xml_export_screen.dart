import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/context/app_context.dart';
import '../../../core/files/save_or_share.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';
import '../data/voucher.dart';
import '../data/voucher_repository.dart';
import 'tally_export_dialog.dart' show kTallyExportMaxDays;

/// Tools → "Export XML" (APP-IMP-04, web T-272): masters and every kind of entry as one file for the user's
/// accounting software, or for another company here.
class BooksXmlExportScreen extends ConsumerStatefulWidget {
  const BooksXmlExportScreen({super.key});
  @override
  ConsumerState<BooksXmlExportScreen> createState() => _BooksXmlExportScreenState();
}

class _BooksXmlExportScreenState extends ConsumerState<BooksXmlExportScreen> {
  late DateTime? _from = ref.read(companyScopeProvider).fy.startDate;
  late DateTime? _to = ref.read(companyScopeProvider).fy.endDate;
  final _types = {...VoucherType.values};
  bool _masters = true;
  bool _openings = false;
  bool _ownTypes = false;

  String? _problem() {
    if (_types.isEmpty) return _masters ? null : 'Choose what to export.';
    final from = _from;
    final to = _to;
    if (from == null || to == null) return 'Pick both dates.';
    if (to.isBefore(from)) return 'To date must be on or after the From date.';
    if (to.difference(from).inDays > kTallyExportMaxDays) return 'Pick at most one financial year at a time.';
    return null;
  }

  Future<void> _download() async {
    final problem = _problem();
    if (problem != null) {
      showSnack(context, problem, error: true);
      return;
    }
    final today = DateTime.now();
    final file = await runWithProgress(
      context,
      () => ref.read(voucherRepositoryProvider).booksXml((
        from: _from ?? today,
        to: _to ?? today,
        types: [
          for (final t in VoucherType.values)
            if (_types.contains(t)) t,
        ],
        masters: _masters,
        openings: _openings,
        ownTypes: _ownTypes,
      )),
    );
    if (file == null || !mounted) return;
    await saveOrShareFile(context, ref, file, title: 'XML file ready', mimeType: 'application/xml', subject: 'XML');
  }

  Widget _check(String title, String? note, bool value, ValueChanged<bool> set) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    dense: true,
    value: value,
    onChanged: (v) => setState(() => set(v ?? false)),
    title: Text(title),
    subtitle: note == null ? null : Text(note),
  );

  @override
  Widget build(BuildContext context) {
    final all = _types.length == VoucherType.values.length;
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Export XML'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          CardSection(
            'Entries',
            color: Accents.green,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            children: [
              DateField(label: 'From', value: _from, required: true, onChanged: (d) => setState(() => _from = d)),
              DateField(label: 'To', value: _to, required: true, onChanged: (d) => setState(() => _to = d)),
              _check('All kinds of entries', null, all, (v) {
                _types.clear();
                if (v) _types.addAll(VoucherType.values);
              }),
              const Divider(height: 1),
              for (final t in VoucherType.values)
                _check(t.plural, null, _types.contains(t), (v) => v ? _types.add(t) : _types.remove(t)),
            ],
          ),
          CardSection(
            'Masters',
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            children: [
              _check(
                'All masters',
                'Groups, ledgers, clients, suppliers, units and items. Without this, only those the entries use.',
                _masters,
                (v) => _masters = v,
              ),
              if (_masters)
                _check(
                  'With opening balances and opening stock',
                  'For a new, empty company. In a company that already has them, importing them again would change them.',
                  _openings,
                  (v) => _openings = v,
                ),
              _check(
                'Separate voucher types named "Aristo …"',
                'Tick this if your accounting software changes the bill numbers on import.',
                _ownTypes,
                (v) => _ownTypes = v,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: FilledButton.icon(
              icon: const Icon(Icons.download_outlined),
              label: const Text('Download XML'),
              onPressed: _download,
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              'Cancelled entries are left out. To bring the file into another company here, '
              'export at most 1,000 entries at a time.',
            ),
          ),
        ],
      ),
    );
  }
}
