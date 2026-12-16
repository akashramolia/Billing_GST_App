import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/context/app_context.dart';
import '../../../core/files/file_service.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../data/voucher_repository.dart';

/// What the user picked in [TallyExportDialog].
typedef TallyExportRequest = ({DateTime from, DateTime to, String voucherType});

/// Longest range the server accepts (web `TallySalesExportActions::MAX_DAYS`).
const kTallyExportMaxDays = 400;

/// Sales invoices list → "Export to Tally (XML)" (APP-SAL-10): asks for the period and the Tally
/// voucher type, downloads the XML from the server, then lets the user save or share it.
Future<void> exportSalesToTally(BuildContext context, WidgetRef ref, {DateTime? from, DateTime? to}) async {
  final fy = ref.read(companyScopeProvider).fy;
  final request = await showDialog<TallyExportRequest>(
    context: context,
    builder: (_) => TallyExportDialog(initialFrom: from ?? fy.startDate, initialTo: to ?? fy.endDate),
  );
  if (request == null || !context.mounted) return;
  final File? file = await runWithProgress(
    context,
    () => ref
        .read(voucherRepositoryProvider)
        .tallySalesXml(from: request.from, to: request.to, voucherType: request.voucherType),
  );
  if (file == null || !context.mounted) return;
  await _saveOrShare(context, ref, file);
}

Future<void> _saveOrShare(BuildContext context, WidgetRef ref, File file) async {
  final files = ref.read(fileServiceProvider);
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: const Text('Tally file ready'), subtitle: Text(file.uri.pathSegments.last)),
          ListTile(
            leading: const Icon(Icons.save_alt),
            title: const Text('Save to phone'),
            onTap: () => Navigator.pop(c, 'save'),
          ),
          ListTile(
            leading: const Icon(Icons.share),
            title: const Text('Share (email, WhatsApp, Drive...)'),
            onTap: () => Navigator.pop(c, 'share'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  try {
    if (choice == 'save') {
      final saved = await files.saveToDevice(file, mimeType: 'application/xml');
      if (saved && context.mounted) showSnack(context, 'Saved ${file.uri.pathSegments.last}');
    } else if (choice == 'share') {
      await files.share(file, subject: 'Sales for Tally');
    }
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

/// Period + Tally voucher type, like the web panel's "Export to Tally (XML)" form.
class TallyExportDialog extends StatefulWidget {
  const TallyExportDialog({super.key, required this.initialFrom, required this.initialTo});
  final DateTime initialFrom;
  final DateTime initialTo;

  @override
  State<TallyExportDialog> createState() => _TallyExportDialogState();
}

class _TallyExportDialogState extends State<TallyExportDialog> {
  late DateTime? _from = widget.initialFrom;
  late DateTime? _to = widget.initialTo;
  final _type = TextEditingController(text: 'Sales');
  String? _error;

  @override
  void dispose() {
    _type.dispose();
    super.dispose();
  }

  void _submit() {
    final from = _from;
    final to = _to;
    final type = _type.text.trim();
    String? error;
    if (from == null || to == null) {
      error = 'Pick both dates.';
    } else if (to.isBefore(from)) {
      error = 'To date must be on or after the From date.';
    } else if (to.difference(from).inDays > kTallyExportMaxDays) {
      error = 'Pick at most one financial year at a time.';
    } else if (type.length > 50) {
      error = 'Voucher type can be at most 50 characters.';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop<TallyExportRequest>(context, (from: from!, to: to!, voucherType: type.isEmpty ? 'Sales' : type));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Export to Tally (XML)'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Posted sales invoices in this period, as an XML file to import in Tally '
              '(Gateway of Tally → Import → Transactions). Ledgers, stock items and units the invoices use '
              'are included.',
            ),
            const SizedBox(height: 8),
            DateField(label: 'From', value: _from, required: true, onChanged: (d) => setState(() => _from = d)),
            DateField(label: 'To', value: _to, required: true, onChanged: (d) => setState(() => _to = d)),
            const SizedBox(height: 6),
            TextField(
              key: const Key('tallyVoucherType'),
              controller: _type,
              maxLength: 50,
              decoration: const InputDecoration(
                labelText: 'Tally voucher type',
                helperText: 'The sales voucher type name in your Tally company, for example Sales or Sales Online.',
                helperMaxLines: 3,
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: const Text('Download')),
      ],
    );
  }
}
