import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../data/master_repositories.dart';

/// Maps API voucher type strings to app route keys.
String voucherRouteKey(String? type) {
  final t = (type ?? '').toLowerCase().replaceAll('-', '_');
  if (t.startsWith('sale')) return 'sales';
  if (t.startsWith('purchase')) return 'purchase';
  if (t.startsWith('receipt')) return 'receipt';
  if (t.startsWith('payment')) return 'payment';
  if (t.startsWith('journal')) return 'journal';
  if (t.startsWith('credit')) return 'credit_note';
  if (t.startsWith('debit')) return 'debit_note';
  return t;
}

String voucherTypeLabel(String? type) => switch (voucherRouteKey(type)) {
  'sales' => 'Sales',
  'purchase' => 'Purchase',
  'receipt' => 'Receipt',
  'payment' => 'Payment',
  'journal' => 'Journal',
  'credit_note' => 'Credit Note',
  'debit_note' => 'Debit Note',
  final other => other,
};

/// Ledger statement with running balance (APP-LED-03).
class StatementView extends ConsumerStatefulWidget {
  const StatementView({super.key, required this.ledgerId});
  final int ledgerId;

  @override
  ConsumerState<StatementView> createState() => _StatementViewState();
}

class _StatementViewState extends ConsumerState<StatementView> {
  DateTime? _from;
  DateTime? _to;
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref
        .read(ledgerExtrasProvider)
        .statement(
          widget.ledgerId,
          from: _from == null ? null : apiDate(_from!),
          to: _to == null ? null : apiDate(_to!),
        );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: DateField(
                  label: 'From',
                  value: _from,
                  clearable: true,
                  onChanged: (d) => setState(() {
                    _from = d;
                    _load();
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DateField(
                  label: 'To',
                  value: _to,
                  clearable: true,
                  onChanged: (d) => setState(() {
                    _to = d;
                    _load();
                  }),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.hasError) return ErrorView(error: snap.error!, onRetry: () => setState(_load));
              if (!snap.hasData) return const LoadingView();
              final body = snap.data!;
              final data = body['data'];
              final map = data is Map ? data.cast<String, dynamic>() : <String, dynamic>{};
              final entries = data is List
                  ? data.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
                  : map.listOfMaps('entries');
              final opening = map.mapOrNull('opening');
              final closing = map.mapOrNull('closing');
              if (entries.isEmpty && opening == null) return const EmptyView(message: 'No transactions in this period');
              return ListView(
                children: [
                  if (opening != null) _balanceTile(context, 'Opening balance', opening),
                  for (final e in entries) _entryTile(context, e),
                  if (closing != null) _balanceTile(context, 'Closing balance', closing),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _balanceTile(BuildContext context, String label, Map<String, dynamic> b) => ListTile(
    dense: true,
    tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
    trailing: Text(
      '${formatInr(b.dec('amount'))} ${(b.strOrNull('dr_cr') ?? b.strOrNull('type') ?? 'dr').toUpperCase() == 'DR' ? 'Dr' : 'Cr'}',
      style: const TextStyle(fontWeight: FontWeight.w600),
    ),
  );

  Widget _entryTile(BuildContext context, Map<String, dynamic> e) {
    final debit = e.dec('debit');
    final credit = e.dec('credit');
    final isDebit = debit > Decimal.zero;
    final balance = e.decOrNull('balance');
    final type = e.strOrNull('voucher_type');
    final id = e.intOrNull('voucher_id');
    return ListTile(
      title: Text(e.str('particulars', e.str('ledger_name', '-'))),
      subtitle: Text(
        '${displayDate(e.dateOrNull('date'))} · ${voucherTypeLabel(type)} ${e.str('voucher_number')}'.trim(),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '${formatInr(isDebit ? debit : credit)} ${isDebit ? 'Dr' : 'Cr'}',
            style: TextStyle(color: isDebit ? null : Colors.green.shade700),
          ),
          if (balance != null)
            Text(
              'Bal ${formatInr(balance.abs())} ${e.str('balance_type', balance >= Decimal.zero ? 'Dr' : 'Cr')}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
      onTap: id == null ? null : () => context.push('/vouchers/${voucherRouteKey(type)}/$id'),
    );
  }
}
