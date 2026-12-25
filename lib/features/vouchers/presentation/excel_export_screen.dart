import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/context/app_context.dart';
import '../../../core/files/save_or_share.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';
import '../data/voucher_repository.dart';
import 'tally_export_dialog.dart' show kTallyExportMaxDays;

/// Tools → "Data Export Excel" (APP-SET-09, web T-280): masters and entries as one file, a sheet for each kind.
class ExcelExportScreen extends ConsumerStatefulWidget {
  const ExcelExportScreen({super.key});
  @override
  ConsumerState<ExcelExportScreen> createState() => _ExcelExportScreenState();
}

class _ExcelExportScreenState extends ConsumerState<ExcelExportScreen> {
  /// Sheet key of the API → label.
  static const _sheets = {
    'clients': 'Clients',
    'suppliers': 'Suppliers',
    'ledgers': 'Ledgers',
    'account_groups': 'Accounting groups',
    'products': 'Products',
    'product_categories': 'Product categories',
    'entries': 'Entries',
    'entry_items': 'Entry items',
  };

  late DateTime? _from = ref.read(companyScopeProvider).fy.startDate;
  late DateTime? _to = ref.read(companyScopeProvider).fy.endDate;
  final _chosen = {..._sheets.keys};

  bool get _dated => _chosen.contains('entries') || _chosen.contains('entry_items');

  String? _problem() {
    if (_chosen.isEmpty) return 'Choose what to export.';
    if (!_dated) return null;
    final (from, to) = (_from, _to);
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
    final fy = ref.read(companyScopeProvider).fy;
    final file = await runWithProgress(
      context,
      () => ref
          .read(voucherRepositoryProvider)
          .booksExcel(
            from: _dated ? _from! : fy.startDate,
            to: _dated ? _to! : fy.endDate,
            sheets: _sheets.keys.where(_chosen.contains).toList(),
          ),
    );
    if (file == null || !mounted) return;
    await saveOrShareFile(
      context,
      ref,
      file,
      title: 'Excel file ready',
      mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      subject: 'Excel',
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const CompanyAppBar(title: 'Data export Excel'),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        CardSection(
          'What to export',
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          children: [
            for (final e in _sheets.entries)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                value: _chosen.contains(e.key),
                onChanged: (v) => setState(() => v == true ? _chosen.add(e.key) : _chosen.remove(e.key)),
                title: Text(e.value),
              ),
          ],
        ),
        if (_dated)
          CardSection(
            'Dates of the entries',
            color: Accents.green,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            children: [
              DateField(label: 'From', value: _from, required: true, onChanged: (d) => setState(() => _from = d)),
              DateField(label: 'To', value: _to, required: true, onChanged: (d) => setState(() => _to = d)),
            ],
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: FilledButton.icon(
            icon: const Icon(Icons.download_outlined),
            label: const Text('Download Excel'),
            onPressed: _download,
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text('Each kind is a sheet of the same file.'),
        ),
      ],
    ),
  );
}
