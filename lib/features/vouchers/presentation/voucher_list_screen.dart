import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/access.dart';
import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';
import '../data/voucher.dart';
import '../data/voucher_repository.dart';
import 'tally_export_dialog.dart';

/// List of vouchers of one type with date/status filters (APP-SAL-01 etc.).
class VoucherListScreen extends ConsumerStatefulWidget {
  const VoucherListScreen({super.key, required this.type, this.note});
  final VoucherType type;

  /// `item` (with stock) or `financial` (without stock) for credit and debit notes; null shows both.
  final String? note;
  @override
  ConsumerState<VoucherListScreen> createState() => _VoucherListScreenState();
}

class _VoucherListScreenState extends ConsumerState<VoucherListScreen> {
  final _controller = PagedListController();
  DateTime? _from;
  DateTime? _to;

  /// `posted`, `cancelled`, or `open`: challans and proformas not billed yet.
  String? _status;

  String get _title => switch (widget.note) {
    'item' => '${widget.type.plural} with stock',
    'financial' => '${widget.type.plural} without stock',
    _ => widget.type.plural,
  };

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(voucherRepositoryProvider);
    final access = ref.watch(accessProvider);
    final (mayExport, mayImport) = (
      access.can('backup.use') && access.has('xml_transfer'),
      access.canOpen('/settings/import-sales-xml'),
    );
    return Scaffold(
      appBar: CompanyAppBar(
        title: _title,
        actions: [
          if (widget.type == VoucherType.purchase && access.canOpen('/purchases/from-pdf'))
            IconButton(
              tooltip: 'Add from PDF',
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: () async {
                await context.push('/purchases/from-pdf');
                _controller.refresh();
              },
            ),
          if (widget.type == VoucherType.sales && (mayExport || mayImport))
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (v) async {
                if (v == 'tally') exportSalesToTally(context, ref, from: _from, to: _to);
                if (v == 'import_xml') {
                  await context.push('/settings/import-sales-xml?only=sales');
                  _controller.refresh();
                }
              },
              itemBuilder: (_) => [
                if (mayExport)
                  const PopupMenuItem(
                    value: 'tally',
                    child: ListTile(
                      leading: Icon(Icons.download),
                      title: Text('Export sales (XML)'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                if (mayImport)
                  const PopupMenuItem(
                    value: 'import_xml',
                    child: ListTile(
                      leading: Icon(Icons.upload_file),
                      title: Text('Import sales (XML)'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
              ],
            ),
        ],
      ),
      floatingActionButton: !access.canOpen('/vouchers/${widget.type.key}/new')
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                await context.push(
                  Uri(
                    path: '/vouchers/${widget.type.key}/new',
                    queryParameters: widget.note == null ? null : {'note': widget.note},
                  ).toString(),
                );
                _controller.refresh();
              },
              icon: const Icon(Icons.add),
              label: Text('New ${widget.type.inText}'),
            ),
      body: PagedListView<Voucher>(
        controller: _controller,
        fetch: (q) => repo.list(widget.type, q),
        searchHint: 'Search number or party',
        filters: {
          'from': _from == null ? null : apiDate(_from!),
          'to': _to == null ? null : apiDate(_to!),
          'status': _status == 'open' ? null : _status,
          'note_type': widget.note,
          'open': _status == 'open' ? 1 : null,
        },
        emptyMessage: 'No ${widget.type.pluralInText} in this period',
        header: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: DateField(
                  label: 'From',
                  value: _from,
                  clearable: true,
                  onChanged: (d) => setState(() => _from = d),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DateField(label: 'To', value: _to, clearable: true, onChanged: (d) => setState(() => _to = d)),
              ),
              const SizedBox(width: 4),
              PopupMenuButton<String?>(
                icon: Icon(Icons.filter_list, color: _status == null ? null : Theme.of(context).colorScheme.primary),
                tooltip: 'Status',
                onSelected: (v) => setState(() => _status = v),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: null, child: Text('All')),
                  if (widget.type.billedAs != null) const PopupMenuItem(value: 'open', child: Text('Not billed yet')),
                  const PopupMenuItem(value: 'posted', child: Text('Active')),
                  const PopupMenuItem(value: 'cancelled', child: Text('Cancelled')),
                ],
              ),
            ],
          ),
        ),
        countLabel: widget.type.pluralInText,
        totalLabels: const {'amount': 'Total'},
        separated: false,
        itemBuilder: (c, v) {
          final theme = Theme.of(c);
          final muted = theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted);
          return OutlineCard(
            onTap: () async {
              await context.push('/vouchers/${widget.type.key}/${v.id}');
              _controller.refresh();
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        v.partyName ?? v.cashBankLedgerName ?? v.reason ?? v.narration ?? '-',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          decoration: v.isCancelled ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatInr(v.amount),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: v.isCancelled ? AristoColors.muted : AristoColors.figure(theme),
                        decoration: v.isCancelled ? TextDecoration.lineThrough : null,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(child: Text('${v.number ?? ''} · ${displayDate(v.date)}', style: muted)),
                    if (v.monthLocked)
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Icon(
                          Icons.lock_outline,
                          size: 14,
                          color: AristoColors.muted,
                          semanticLabel: 'Month locked',
                        ),
                      ),
                    if (v.billedIn != null) const StatusPill('BILLED', color: Accents.green),
                    if (v.isCancelled) const StatusPill('CANCELLED', color: Accents.red),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
