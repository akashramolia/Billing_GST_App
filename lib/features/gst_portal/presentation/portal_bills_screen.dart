import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/files/pick_file.dart';
import '../../../core/files/save_or_share.dart';
import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/network/paged.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';
import '../../vouchers/presentation/pdf_view_screen.dart';
import '../data/gst_portal.dart';
import 'portal_forms.dart';

/// What the screen is for, one per menu item (Akash's list: Generate, Cancel, Print; the register is a report).
enum PortalMode { generate, cancel, print }

/// E-way bill and e-invoice lists (APP-EWB-01, APP-EIN-01, web module 28).
class PortalBillsScreen extends ConsumerStatefulWidget {
  const PortalBillsScreen({super.key, required this.portal, required this.mode});
  final GstPortal portal;
  final PortalMode mode;

  @override
  ConsumerState<PortalBillsScreen> createState() => _PortalBillsScreenState();
}

class _PortalBillsScreenState extends ConsumerState<PortalBillsScreen> {
  final _controller = PagedListController();
  final _picked = <int>{};
  bool _all = false;

  GstPortal get portal => widget.portal;
  bool get _eway => portal == GstPortal.eway;
  bool get _generate => widget.mode == PortalMode.generate;
  GstPortalRepository get _repo => ref.read(gstPortalRepositoryProvider);

  String get _title => switch (widget.mode) {
    PortalMode.generate => 'Generate ${portal.label.toLowerCase()}',
    PortalMode.cancel => 'Cancel ${portal.label.toLowerCase()}',
    PortalMode.print => 'Print ${portal.label.toLowerCase()}',
  };

  void _changed() {
    setState(_picked.clear);
    _controller.refresh();
  }

  Future<Paged<PortalBill>> _fetch(ListQuery q) =>
      _generate ? _repo.pending(portal, q, all: _all) : _repo.register(portal, q, status: 'active');

  Future<void> _makeFile() async {
    final file = await runWithProgress(context, () => _repo.portalFile(portal, _picked.toList()));
    if (file == null || !mounted) return;
    await saveOrShareFile(
      context,
      ref,
      file,
      title: '${portal.label} file ready',
      mimeType: 'application/json',
      subject: '${portal.label} file',
    );
  }

  Future<void> _import() async {
    final file = await pickLocalFile(['json', 'txt']);
    if (file == null || !mounted) return;
    final r = await runWithProgress(context, () => _repo.importAnswer(file));
    if (r == null || !mounted) return;
    final skipped = r['skipped'] is List ? r['skipped'] as List : const [];
    if (skipped.isEmpty) {
      showSnack(context, importLine(r.intOf('added'), 0));
    } else {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(importLine(r.intOf('added'), skipped.length)),
          content: SingleChildScrollView(child: Text(skipped.join('\n'))),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
    }
    _changed();
  }

  /// Actions of one bill that waits for its number.
  Future<void> _open(PortalBill b) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text('${b.number} · ${b.party}'), subtitle: Text(formatInr(b.amount))),
            if (_eway)
              ListTile(
                leading: const Icon(Icons.local_shipping_outlined),
                title: Text(b.transport == null ? 'Add transport details' : 'Change transport details'),
                onTap: () => Navigator.pop(c, 'transport'),
              ),
            if (!_eway || b.transport != null)
              ListTile(
                leading: const Icon(Icons.pin_outlined),
                title: Text(_eway ? 'Enter e-way bill number' : 'Enter IRN'),
                onTap: () => Navigator.pop(c, 'number'),
              ),
            ListTile(
              leading: const Icon(Icons.receipt_long),
              title: const Text('Open the bill'),
              onTap: () => Navigator.pop(c, 'bill'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'bill') {
      await context.push('/vouchers/${b.voucherType}/${b.voucherId}');
      _controller.refresh();
      return;
    }
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          choice == 'transport' ? TransportForm(bill: b) : (_eway ? EwayNumberForm(bill: b) : IrnForm(bill: b)),
    );
    if (saved == true) _changed();
  }

  Future<void> _cancel(PortalBill b) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => PortalCancelForm(portal: portal, bill: b),
    );
    if (done == true) _changed();
  }

  Future<void> _print(PortalBill b) async {
    final file = await runWithProgress(context, () => _repo.ewayPdf(b.recordId!, b.portalNumber!));
    if (file == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfViewScreen(file: file, title: 'E-way bill ${b.portalNumber}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: CompanyAppBar(
      title: _title,
      actions: [
        IconButton(
          tooltip: 'Register',
          icon: const Icon(Icons.list_alt),
          onPressed: () => context.push('/reports/${_eway ? 'eway-bill-register' : 'e-invoice-register'}'),
        ),
      ],
    ),
    body: PagedListView<PortalBill>(
      controller: _controller,
      showSearch: false,
      fetch: _fetch,
      filters: {'all': _all ? 1 : null},
      header: _header(),
      separated: false,
      countLabel: 'bills',
      totalLabels: const {'amount': 'Total'},
      emptyMessage: switch (widget.mode) {
        PortalMode.generate =>
          _eway && !_all
              ? 'No bill above the e-way bill limit is waiting. Tick "Show smaller bills too" to see the rest.'
              : 'No bill is waiting for its number',
        _ => 'No active ${portal.label.toLowerCase()}',
      },
      itemBuilder: (c, b) => _card(b),
    ),
    bottomNavigationBar: !_generate || _picked.isEmpty
        ? null
        : SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: FilledButton.icon(
                onPressed: _makeFile,
                icon: const Icon(Icons.file_download_outlined),
                label: Text('Make portal file (${_picked.length})'),
              ),
            ),
          ),
  );

  Widget? _header() {
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    if (!_generate) {
      return widget.mode == PortalMode.cancel
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Text(
                'Cancel it on the government portal first (possible for 24 hours), then here. '
                'After that the bill can be changed again.',
                style: muted,
              ),
            )
          : null;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              _eway
                  ? 'Tap a bill to add its transport. Tick the bills, make the file, upload it on the e-way bill portal, '
                        'then tap each bill to enter its number.'
                  : 'Tick the bills, make the file and upload it on the e-invoice portal. '
                        'Then read the portal\'s answer file here, or tap a bill to enter its IRN.',
              style: muted,
            ),
          ),
          if (_eway)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Show smaller bills too'),
              value: _all,
              onChanged: (v) => setState(() {
                _all = v ?? false;
                _picked.clear();
              }),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.upload_file),
                label: const Text('Read the portal\'s answer file'),
                onPressed: _import,
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(PortalBill b) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    // Only a bill with everything filled in can go into a file.
    final ready = b.problems.isEmpty && (!_eway || b.transport != null);
    return OutlineCard(
      onTap: switch (widget.mode) {
        PortalMode.generate => () => _open(b),
        PortalMode.cancel => () => _cancel(b),
        PortalMode.print => () => _print(b),
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_generate)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SizedBox.square(
                dimension: 24,
                child: Checkbox(
                  value: _picked.contains(b.voucherId),
                  onChanged: !ready
                      ? null
                      : (on) => setState(() => on == true ? _picked.add(b.voucherId) : _picked.remove(b.voucherId)),
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(b.party, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatInr(b.amount),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AristoColors.figure(theme),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text([b.number, displayDate(b.date), ?b.gstin].join(' · '), style: muted),
                if (b.portalNumber != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      _eway ? 'E-way bill ${b.portalNumber}' : 'IRN ${b.portalNumber}',
                      style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                if (b.validUntil != null) Text('Valid until ${displayDate(b.validUntil)}', style: muted),
                if (_eway && b.transport != null) Text(b.transport!.line, style: muted),
                if (_generate && _eway && b.transport == null)
                  Text('Tap to add transport details', style: muted?.copyWith(color: AristoColors.orange)),
                for (final p in b.problems) Text(p, style: muted?.copyWith(color: theme.colorScheme.error)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "3 IRN saved, 1 left out".
String importLine(int added, int skipped) => '$added IRN saved${skipped == 0 ? '' : ', $skipped left out'}';
