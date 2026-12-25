import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/access.dart';
import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../../app/theme.dart';
import '../../history/presentation/history_screen.dart';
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
      floatingActionButton: !ref.watch(accessProvider).canOpen('${_base(widget.mode)}/new')
          ? null
          : FloatingActionButton(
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

/// Detail: Info · (party) Outstanding · Statement tabs; Sales/Purchases, History and Delete in the ⋮ menu
/// (APP-HIS-01, APP-UI-03: no History tab, Reports-menu look).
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

  String get _txLabel => widget.mode == LedgerMode.client ? 'Sales invoices' : 'Purchases';

  /// New bill, new receipt or payment of this party.
  List<String> get _quickRoutes => widget.mode == LedgerMode.client
      ? const ['/vouchers/sales/new', '/vouchers/receipt/new']
      : const ['/vouchers/purchase/new', '/vouchers/payment/new'];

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

  Future<void> _menu(String action, Ledger l) async {
    switch (action) {
      case 'transactions':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: Text('$_txLabel · ${l.name}')),
              body: _PartyHistory(mode: widget.mode, id: l.id),
            ),
          ),
        );
      case 'history':
        await openHistory(context, title: l.name, path: '${_base(widget.mode)}/${l.id}/audit');
      case 'delete':
        await _delete(l);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isParty = widget.mode != LedgerMode.ledger;
    final access = ref.watch(accessProvider);
    final area = widget.mode.resource;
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
          if (isParty) const Tab(text: 'Outstanding'),
          const Tab(text: 'Statement'),
        ];
        return DefaultTabController(
          length: tabs.length,
          child: Scaffold(
            appBar: AppBar(
              title: Text(l.name),
              bottom: TabBar(tabs: tabs),
              actions: [
                if (!l.isSystem && access.can('$area.edit'))
                  IconButton(
                    tooltip: 'Edit',
                    icon: const Icon(Icons.edit),
                    onPressed: () async {
                      final saved = await context.push<Ledger>('${_base(widget.mode)}/${l.id}/edit');
                      if (saved != null) {
                        setState(() => _future = ledgerRepoFor(ref, widget.mode).get(widget.id));
                      }
                    },
                  ),
                PopupMenuButton<String>(
                  onSelected: (a) => _menu(a, l),
                  itemBuilder: (_) => [
                    if (isParty) PopupMenuItem(value: 'transactions', child: Text(_txLabel)),
                    const PopupMenuItem(value: 'history', child: Text('History')),
                    if (!access.can('$area.delete'))
                      ...const <PopupMenuEntry<String>>[]
                    else if (l.canDelete)
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      )
                    else if (!l.isSystem)
                      const PopupMenuItem(enabled: false, child: Text('Used in transactions, cannot be deleted')),
                  ],
                ),
              ],
            ),
            body: TabBarView(
              children: [
                _info(l),
                if (isParty) _PartyOutstanding(mode: widget.mode, id: l.id),
                StatementView(ledgerId: l.id),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _info(Ledger l) {
    final pillColor = switch (widget.mode) {
      LedgerMode.client => Accents.green,
      LedgerMode.supplier => AristoColors.orange,
      LedgerMode.ledger => Theme.of(context).colorScheme.primary,
    };
    final place = [l.city, l.stateName].whereType<String>().where((x) => x.isNotEmpty).join(', ');
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        DetailHeader(
          pill: widget.mode.label,
          pillColor: pillColor,
          meta: l.groupName,
          title: l.name,
          lines: [
            if (widget.mode != LedgerMode.ledger) l.gstin == null ? 'Unregistered' : 'GSTIN ${l.gstin}',
            if (place.isNotEmpty) place,
          ],
          figure: l.balance == null ? null : '${formatInr(l.balance!.amount)} ${l.balance!.side}',
          figureLabel: 'Current balance',
          figureColor: l.balance == null || l.balance!.isDebit ? null : Accents.green,
          badges: [
            if (!l.isActive) const StatusPill('INACTIVE', color: Accents.red),
            if (l.isSystem) const StatusPill('SYSTEM', color: AristoColors.muted),
          ],
        ),
        InfoSection(
          'Contact',
          color: Accents.green,
          rows: [
            ('Mobile', l.mobile),
            ('Email', l.email),
            ('Address', l.address),
            ('City', l.city),
            (
              'State',
              l.stateName == null ? null : (l.stateCode == null ? l.stateName : '${l.stateName} (${l.stateCode})'),
            ),
            ('Pincode', l.pincode),
          ],
        ),
        InfoSection(
          'Tax & credit',
          color: Accents.purple,
          rows: [
            ('Group', l.groupName),
            ('GSTIN', l.gstin),
            ('PAN', l.pan),
            ('Opening', l.opening == null ? null : '${formatInr(l.opening!.amount)} ${l.opening!.side}'),
            ('Credit limit', l.creditLimit == null ? null : formatInr(l.creditLimit)),
            ('Credit days', l.creditDays?.toString()),
            if (widget.mode != LedgerMode.ledger) ('Bill-by-bill', l.billByBill ? 'Yes' : 'No'),
          ],
        ),
        InfoSection(
          'Bank',
          color: AristoColors.orange,
          rows: [('Bank', l.bankName), ('Account no.', l.accountNo), ('IFSC', l.ifsc)],
        ),
        if (widget.mode != LedgerMode.ledger) ...[
          if (_quickRoutes.any(ref.watch(accessProvider).canOpen))
            const SectionTitle('Quick actions', color: Accents.teal),
          TileGrid(
            children: [
              if (ref.watch(accessProvider).canOpen(_quickRoutes.first))
                MenuTile(
                  title: widget.mode == LedgerMode.client ? 'New sales invoice' : 'New purchase',
                  icon: widget.mode == LedgerMode.client ? Icons.receipt_long : Icons.shopping_cart_outlined,
                  color: Theme.of(context).colorScheme.primary,
                  onTap: () => context.push('${_quickRoutes.first}?party_id=${l.id}'),
                ),
              if (ref.watch(accessProvider).canOpen(_quickRoutes.last))
                MenuTile(
                  title: widget.mode == LedgerMode.client ? 'Record receipt' : 'Record payment',
                  icon: Icons.payments_outlined,
                  color: Accents.green,
                  onTap: () => context.push('${_quickRoutes.last}?party_id=${l.id}'),
                ),
            ],
          ),
        ],
      ],
    );
  }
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

/// Outstanding tab: pending bills in the Reports look (APP-UI-04, Akash 21 Dec). Reads the API's
/// `bill_no`, `bill_date`, `pending` and `meta.total_pending` (older names still accepted).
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
      builder: (body) {
        final o = PartyOutstanding.fromBody(body);
        final receivable = mode == LedgerMode.client;
        return RefreshIndicator(
          onRefresh: () => ref.refresh(_outstandingProvider(key).future),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(top: 8, bottom: 16),
                  children: [
                    SummaryCard(
                      label: receivable ? 'To receive' : 'To pay',
                      value: formatInr(o.total),
                      sub: o.bills.isEmpty ? 'No pending bills' : null,
                      rest: [
                        ('Bills', '${o.bills.length}'),
                        ('Overdue', formatInr(o.overdueTotal).replaceFirst('₹ ', '')),
                        ('Oldest overdue', o.maxOverdueDays == 0 ? '-' : '${o.maxOverdueDays} days'),
                      ],
                    ),
                    if (o.bills.isNotEmpty) SectionTitle('Pending bills', count: o.bills.length),
                    for (final b in o.bills)
                      AmountCard(
                        title: b.billNo,
                        amount: formatInr(b.pending),
                        amountColor: b.overdueDays > 0 ? Accents.red : null,
                        details: [
                          displayDate(b.date),
                          if (b.dueDate != null) 'Due ${displayDate(b.dueDate)}',
                          if (b.amount != null && b.amount != b.pending) 'Bill ${formatInr(b.amount!)}',
                        ],
                        footer: [
                          if (b.overdueDays > 0) StatusPill('${b.overdueDays} DAYS OVERDUE', color: Accents.red),
                        ],
                        onTap: b.voucherId == null
                            ? null
                            : () => context.push('/vouchers/${receivable ? 'sales' : 'purchase'}/${b.voucherId}'),
                      ),
                    if (o.bills.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: EmptyView(message: 'No pending bills'),
                      ),
                  ],
                ),
              ),
              if (o.bills.isNotEmpty)
                TotalsBar(count: o.bills.length, countLabel: 'bills', extra: ['Pending: ${formatInr(o.total)}']),
            ],
          ),
        );
      },
    );
  }
}

/// One pending bill of a client or supplier.
class OutstandingBill {
  const OutstandingBill({
    required this.billNo,
    required this.pending,
    this.date,
    this.dueDate,
    this.amount,
    this.overdueDays = 0,
    this.voucherId,
  });
  final String billNo;
  final Decimal pending;
  final DateTime? date;
  final DateTime? dueDate;
  final Decimal? amount;
  final int overdueDays;
  final int? voucherId;

  static OutstandingBill fromJson(Map<String, dynamic> b) => OutstandingBill(
    billNo: b.str('bill_no', b.str('bill_reference', b.str('voucher_number', '-'))),
    pending: b.decOrNull('pending') ?? b.decOrNull('pending_amount') ?? Decimal.zero,
    date: b.dateOrNull('bill_date') ?? b.dateOrNull('date'),
    dueDate: b.dateOrNull('due_date'),
    amount: b.decOrNull('amount'),
    overdueDays: b.intOrNull('overdue_days') ?? 0,
    voucherId: b.intOrNull('voucher_id'),
  );
}

/// The `/clients|suppliers/{id}/outstanding` response: bills plus the total pending.
class PartyOutstanding {
  const PartyOutstanding(this.bills, this.total);
  final List<OutstandingBill> bills;
  final Decimal total;

  Decimal get overdueTotal => sum(bills.where((b) => b.overdueDays > 0).map((b) => b.pending));
  int get maxOverdueDays => bills.fold(0, (m, b) => b.overdueDays > m ? b.overdueDays : m);

  static PartyOutstanding fromBody(Map<String, dynamic> body) {
    final data = body['data'];
    final map = data is Map ? data.cast<String, dynamic>() : <String, dynamic>{};
    final rows = data is List ? unwrapList(body) : map.listOfMaps('bills');
    final bills = rows.map(OutstandingBill.fromJson).toList();
    final meta = body.mapOrNull('meta') ?? const <String, dynamic>{};
    final total = meta.decOrNull('total_pending') ?? map.decOrNull('total') ?? sum(bills.map((b) => b.pending));
    return PartyOutstanding(bills, total);
  }
}
