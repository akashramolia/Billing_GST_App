import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/paged_list.dart';
import '../../company/presentation/company_screens.dart';
import '../data/voucher.dart';
import '../data/voucher_repository.dart';
import 'tally_export_dialog.dart';

/// List of vouchers of one type with date/status filters (APP-SAL-01 etc.).
class VoucherListScreen extends ConsumerStatefulWidget {
  const VoucherListScreen({super.key, required this.type});
  final VoucherType type;
  @override
  ConsumerState<VoucherListScreen> createState() => _VoucherListScreenState();
}

class _VoucherListScreenState extends ConsumerState<VoucherListScreen> {
  final _controller = PagedListController();
  DateTime? _from;
  DateTime? _to;
  String? _status;

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(voucherRepositoryProvider);
    return Scaffold(
      appBar: CompanyAppBar(
        title: widget.type.plural,
        actions: [
          if (widget.type == VoucherType.sales)
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (v) {
                if (v == 'tally') exportSalesToTally(context, ref, from: _from, to: _to);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'tally',
                  child: ListTile(
                    leading: Icon(Icons.download),
                    title: Text('Export to Tally (XML)'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.push('/vouchers/${widget.type.key}/new');
          _controller.refresh();
        },
        icon: const Icon(Icons.add),
        label: Text('New ${widget.type.label.toLowerCase()}'),
      ),
      body: PagedListView<Voucher>(
        controller: _controller,
        fetch: (q) => repo.list(widget.type, q),
        searchHint: 'Search number or party',
        filters: {
          'from': _from == null ? null : apiDate(_from!),
          'to': _to == null ? null : apiDate(_to!),
          'status': _status,
        },
        emptyMessage: 'No ${widget.type.plural.toLowerCase()} in this period',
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
                itemBuilder: (_) => const [
                  PopupMenuItem(value: null, child: Text('All')),
                  PopupMenuItem(value: 'posted', child: Text('Active')),
                  PopupMenuItem(value: 'cancelled', child: Text('Cancelled')),
                ],
              ),
            ],
          ),
        ),
        footerBuilder: (c, total) => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          color: Theme.of(c).colorScheme.surfaceContainerHighest,
          child: Text('$total ${widget.type.plural.toLowerCase()}', textAlign: TextAlign.center),
        ),
        itemBuilder: (c, v) => ListTile(
          title: Row(
            children: [
              Expanded(
                child: Text(v.partyName ?? v.cashBankLedgerName ?? v.narration ?? '-', overflow: TextOverflow.ellipsis),
              ),
              Text(
                formatInr(v.amount),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  decoration: v.isCancelled ? TextDecoration.lineThrough : null,
                ),
              ),
            ],
          ),
          subtitle: Row(
            children: [
              Expanded(child: Text('${v.number ?? ''} · ${displayDate(v.date)}')),
              if (v.isCancelled)
                Text('CANCELLED', style: TextStyle(color: Theme.of(c).colorScheme.error, fontSize: 12)),
            ],
          ),
          onTap: () async {
            await context.push('/vouchers/${widget.type.key}/${v.id}');
            _controller.refresh();
          },
        ),
      ),
    );
  }
}
