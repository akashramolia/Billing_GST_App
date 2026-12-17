import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../company/presentation/company_screens.dart';
import '../data/master_repositories.dart';
import '../data/models.dart';
import 'ledger_form_screen.dart';
import 'statement_view.dart';

String _base(LedgerMode m) => '/${m.resource}';

final _historyProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, (String, int)>(
  (ref, k) => ref.watch(ledgerExtrasProvider).partyHistory(k.$1, k.$2),
);
final _outstandingProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, (String, int)>(
  (ref, k) => ref.watch(ledgerExtrasProvider).partyOutstanding(k.$1, k.$2),
);

/// List screen for ledgers, clients or suppliers (APP-LED-01, APP-CLI-01, APP-SUP-01).
class LedgerListScreen extends ConsumerStatefulWidget {
  const LedgerListScreen({super.key, required this.mode, this.groupId, this.groupName});
  final LedgerMode mode;
  final int? groupId;
  final String? groupName;

  @override
  ConsumerState<LedgerListScreen> createState() => _LedgerListScreenState();
}

class _LedgerListScreenState extends ConsumerState<LedgerListScreen> {
  final _controller = PagedListController();

  String get _title => switch (widget.mode) {
    LedgerMode.ledger => widget.groupName ?? 'Ledgers',
    LedgerMode.client => 'Clients',
    LedgerMode.supplier => 'Suppliers',
  };

  @override
  Widget build(BuildContext context) {
    final repo = ledgerRepoFor(ref, widget.mode);
    final isParty = widget.mode != LedgerMode.ledger;
    return Scaffold(
      appBar: CompanyAppBar(title: _title),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          if (await context.push<Ledger>('${_base(widget.mode)}/new') != null) _controller.refresh();
        },
        child: const Icon(Icons.add),
      ),
      body: PagedListView<Ledger>(
        controller: _controller,
        fetch: repo.list,
        countLabel: switch (widget.mode) {
          LedgerMode.ledger => 'ledgers',
          LedgerMode.client => 'clients',
          LedgerMode.supplier => 'suppliers',
        },
        totalLabels: const {'debit': 'Dr', 'credit': 'Cr'},
        filters: {if (widget.groupId != null) 'group_id': widget.groupId},
        searchHint: isParty ? 'Search name, GSTIN or mobile' : 'Search ledgers',
        emptyMessage: 'No ${widget.mode.label.toLowerCase()}s yet',
        itemBuilder: (c, l) => ListTile(
          title: Text(l.name),
          subtitle: Text(
            isParty
                ? [l.gstin ?? 'Unregistered', l.city ?? l.stateName].whereType<String>().join(' · ')
                : (l.groupName ?? ''),
          ),
          trailing: l.balance == null
              ? null
              : Text(
                  '${formatInr(l.balance!.amount)} ${l.balance!.side}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: l.balance!.isDebit ? null : Colors.green.shade700,
                  ),
                ),
          onTap: () async {
            await context.push('${_base(widget.mode)}/${l.id}');
            _controller.refresh();
          },
        ),
      ),
    );
  }
}

/// Detail: info + (party) history/outstanding + statement.
class LedgerDetailScreen extends ConsumerStatefulWidget {
  const LedgerDetailScreen({super.key, required this.mode, required this.id});
  final LedgerMode mode;
  final int id;

  @override
  ConsumerState<LedgerDetailScreen> createState() => _LedgerDetailScreenState();
}

class _LedgerDetailScreenState extends ConsumerState<LedgerDetailScreen> {
  late Future<Ledger> _future;

  @override
  void initState() {
    super.initState();
    _future = ledgerRepoFor(ref, widget.mode).get(widget.id);
  }

  Future<void> _delete(Ledger l) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete ${widget.mode.label.toLowerCase()}?',
      message: 'Delete "${l.name}"? This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final done = await runWithProgress(
      context,
      () => ledgerRepoFor(ref, widget.mode).delete(l.id).then((_) => true),
      success: 'Deleted',
    );
    if (done == true && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isParty = widget.mode != LedgerMode.ledger;
    return FutureBuilder<Ledger>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: ErrorView(
              error: snap.error!,
              onRetry: () => setState(() => _future = ledgerRepoFor(ref, widget.mode).get(widget.id)),
            ),
          );
        }
        if (!snap.hasData) return Scaffold(appBar: AppBar(), body: const LoadingView());
        final l = snap.data!;
        final tabs = [
          const Tab(text: 'Info'),
          if (isParty) const Tab(text: 'History'),
          if (isParty) const Tab(text: 'Outstanding'),
          const Tab(text: 'Statement'),
        ];
        return DefaultTabController(
          length: tabs.length,
          child: Scaffold(
            appBar: AppBar(
              title: Text(l.name),
              bottom: TabBar(tabs: tabs, isScrollable: tabs.length > 3),
              actions: [
                if (!l.isSystem)
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () async {
                      final saved = await context.push<Ledger>('${_base(widget.mode)}/${l.id}/edit');
                      if (saved != null) {
                        setState(() => _future = ledgerRepoFor(ref, widget.mode).get(widget.id));
                      }
                    },
                  ),
                if (l.canDelete)
                  IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(l))
                else
                  const Tooltip(
                    message: 'Used in transactions — cannot be deleted',
                    child: Padding(padding: EdgeInsets.all(12), child: Icon(Icons.lock_outline)),
                  ),
              ],
            ),
            body: TabBarView(
              children: [
                _info(l),
                if (isParty) _PartyHistory(mode: widget.mode, id: l.id),
                if (isParty) _PartyOutstanding(mode: widget.mode, id: l.id),
                StatementView(ledgerId: l.id),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _info(Ledger l) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      if (l.balance != null)
        Card(
          child: ListTile(
            title: const Text('Current balance'),
            trailing: Text(
              '${formatInr(l.balance!.amount)} ${l.balance!.side}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      InfoRow('Group', l.groupName),
      if (l.opening != null) InfoRow('Opening', '${formatInr(l.opening!.amount)} ${l.opening!.side}'),
      InfoRow('GSTIN', l.gstin),
      InfoRow('PAN', l.pan),
      InfoRow('Address', l.address),
      InfoRow('City', l.city),
      InfoRow('State', l.stateName == null ? null : '${l.stateName} (${l.stateCode ?? ''})'),
      InfoRow('Pincode', l.pincode),
      InfoRow('Mobile', l.mobile),
      InfoRow('Email', l.email),
      InfoRow('Credit limit', l.creditLimit == null ? null : formatInr(l.creditLimit)),
      InfoRow('Credit days', l.creditDays?.toString()),
      InfoRow('Bank', l.bankName),
      InfoRow('Account no.', l.accountNo),
      InfoRow('IFSC', l.ifsc),
      if (widget.mode == LedgerMode.client)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: FilledButton.icon(
            icon: const Icon(Icons.receipt_long),
            label: const Text('New sales invoice'),
            onPressed: () => context.push('/vouchers/sales/new?party_id=${l.id}'),
          ),
        ),
      if (widget.mode == LedgerMode.supplier)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: FilledButton.icon(
            icon: const Icon(Icons.shopping_cart),
            label: const Text('New purchase'),
            onPressed: () => context.push('/vouchers/purchase/new?party_id=${l.id}'),
          ),
        ),
    ],
  );
}

class _PartyHistory extends ConsumerWidget {
  const _PartyHistory({required this.mode, required this.id});
  final LedgerMode mode;
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (mode.resource, id);
    return AsyncView<Map<String, dynamic>>(
      value: ref.watch(_historyProvider(key)),
      onRetry: () => ref.invalidate(_historyProvider(key)),
      builder: (result) {
        final snap = AsyncData(result);
        final rows = unwrapList(snap.value);
        if (rows.isEmpty) {
          return EmptyView(message: mode == LedgerMode.client ? 'No sales yet' : 'No purchases yet');
        }
        final active = rows.where((r) => r.str('status') != 'cancelled');
        return Column(
          children: [
            Expanded(child: _historyList(rows)),
            TotalsBar(
              count: rows.length,
              countLabel: 'vouchers',
              extra: ['Total: ${formatInr(sum(active.map((r) => r.dec('grand_total'))))}'],
            ),
          ],
        );
      },
    );
  }

  Widget _historyList(List<Map<String, dynamic>> rows) => ListView.separated(
    itemCount: rows.length,
    separatorBuilder: (_, _) => const Divider(height: 1),
    itemBuilder: (c, i) {
      final r = rows[i];
      final cancelled = r.str('status') == 'cancelled';
      return ListTile(
        title: Text(
          '${voucherTypeLabel(r.strOrNull('type') ?? r.strOrNull('voucher_type'))} ${r.str('voucher_number')}',
        ),
        subtitle: Text(displayDate(r.dateOrNull('date')) + (cancelled ? ' · CANCELLED' : '')),
        trailing: Text(
          formatInr(r.dec('grand_total')),
          style: TextStyle(decoration: cancelled ? TextDecoration.lineThrough : null),
        ),
        onTap: () =>
            c.push('/vouchers/${voucherRouteKey(r.strOrNull('type') ?? r.strOrNull('voucher_type'))}/${r.intOf('id')}'),
      );
    },
  );
}

class _PartyOutstanding extends ConsumerWidget {
  const _PartyOutstanding({required this.mode, required this.id});
  final LedgerMode mode;
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (mode.resource, id);
    return AsyncView<Map<String, dynamic>>(
      value: ref.watch(_outstandingProvider(key)),
      onRetry: () => ref.invalidate(_outstandingProvider(key)),
      builder: (result) {
        final snap = AsyncData(result);
        final body = snap.value;
        final data = body['data'];
        final map = data is Map ? data.cast<String, dynamic>() : <String, dynamic>{};
        final bills = data is List ? unwrapList(body) : map.listOfMaps('bills');
        final total = map.decOrNull('total') ?? sum(bills.map((b) => b.dec('pending_amount')));
        return ListView(
          children: [
            ListTile(
              title: const Text('Total outstanding', style: TextStyle(fontWeight: FontWeight.bold)),
              trailing: Text(formatInr(total), style: Theme.of(context).textTheme.titleMedium),
            ),
            const Divider(height: 1),
            if (bills.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No pending bills')),
            for (final b in bills)
              ListTile(
                title: Text(b.str('bill_reference', b.str('voucher_number'))),
                subtitle: Text(
                  [
                    displayDate(b.dateOrNull('date')),
                    if (b.dateOrNull('due_date') != null) 'Due ${displayDate(b.dateOrNull('due_date'))}',
                    if (b.intOrNull('overdue_days') != null && b.intOf('overdue_days') > 0)
                      '${b.intOf('overdue_days')} days overdue',
                  ].join(' · '),
                ),
                trailing: Text(formatInr(b.dec('pending_amount'))),
              ),
          ],
        );
      },
    );
  }
}
