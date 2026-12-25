import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../vouchers/data/voucher.dart';
import '../data/master_repositories.dart';

/// Maps API voucher type strings to app route keys.
String voucherRouteKey(String? type) {
  final t = (type ?? '').toLowerCase().replaceAll('-', '_');
  if (VoucherType.fromKey(t) != null) return t;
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
  final other => VoucherType.fromKey(other)?.label ?? other,
};

/// One line of a ledger statement as the API sends it (`GET /ledgers/{id}/statement`).
class StatementLine {
  const StatementLine({
    required this.particulars,
    this.date,
    this.type,
    this.number,
    this.voucherId,
    this.debit,
    this.credit,
    this.balance,
    this.narration,
  });
  final String particulars;
  final DateTime? date;
  final String? type;
  final String? number;
  final int? voucherId;
  final Decimal? debit;
  final Decimal? credit;

  /// Running balance as display text, e.g. "12,000.00 Dr".
  final String? balance;
  final String? narration;

  bool get isOpening => voucherId == null && type == null && particulars.toLowerCase().startsWith('opening');

  static StatementLine fromJson(Map<String, dynamic> e) {
    final bal = e['balance'];
    final n = bal is num ? Decimal.tryParse('$bal') : null;
    return StatementLine(
      particulars: e.str('particulars', e.str('ledger_name', '-')),
      date: e.dateOrNull('date'),
      type: e.strOrNull('voucher_type'),
      number: e.strOrNull('voucher_number'),
      voucherId: e.intOrNull('voucher_id'),
      debit: e.decOrNull('debit'),
      credit: e.decOrNull('credit'),
      balance: n != null
          ? '${formatInr(n.abs()).replaceFirst('₹ ', '')} ${e.str('balance_type', n >= Decimal.zero ? 'Dr' : 'Cr')}'
          : (bal == null ? null : '$bal'),
      narration: e.strOrNull('narration'),
    );
  }
}

/// The whole statement: lines plus opening, debit/credit totals and closing.
class LedgerStatementData {
  const LedgerStatementData(this.lines, {this.opening, this.debit, this.credit, this.closing, this.closingLabel});
  final List<StatementLine> lines;
  final Decimal? opening;
  final Decimal? debit;
  final Decimal? credit;
  final Decimal? closing;
  final String? closingLabel;

  /// Lines without the opening-balance row (that figure is in the summary card).
  List<StatementLine> get entries => lines.where((l) => !l.isOpening).toList();

  static String drCr(Decimal? signed) =>
      signed == null ? '-' : '${formatInr(signed.abs()).replaceFirst('₹ ', '')} ${signed < Decimal.zero ? 'Cr' : 'Dr'}';

  static LedgerStatementData fromBody(Map<String, dynamic> body) {
    final data = body['data'];
    final map = data is Map ? data.cast<String, dynamic>() : <String, dynamic>{};
    final rows = data is List
        ? data.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
        : map.listOfMaps('entries');
    final totals = body.mapOrNull('meta')?.mapOrNull('totals') ?? const <String, dynamic>{};
    // Older shape: {opening: {amount, dr_cr}, closing: {...}} inside data.
    Decimal? signedOf(Map<String, dynamic>? b) {
      if (b == null) return null;
      final a = b.decOrNull('amount') ?? Decimal.zero;
      return (b.strOrNull('dr_cr') ?? b.strOrNull('type') ?? 'dr').toLowerCase() == 'cr' ? -a : a;
    }

    final closing = totals.decOrNull('closing') ?? signedOf(map.mapOrNull('closing'));
    return LedgerStatementData(
      rows.map(StatementLine.fromJson).toList(),
      opening: totals.decOrNull('opening') ?? signedOf(map.mapOrNull('opening')),
      debit: totals.decOrNull('debit'),
      credit: totals.decOrNull('credit'),
      closing: closing,
      closingLabel: totals.strOrNull('closing_label') ?? (closing == null ? null : drCr(closing)),
    );
  }
}

/// Ledger statement with running balance (APP-LED-03), in the Reports look (APP-UI-04, Akash 21 Dec).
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
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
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
              final st = LedgerStatementData.fromBody(snap.data!);
              final entries = st.entries;
              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(top: 8, bottom: 16),
                      children: [
                        SummaryCard(
                          label: 'Closing balance',
                          value: st.closingLabel == null ? '-' : '₹ ${st.closingLabel}',
                          rest: [
                            ('Opening', LedgerStatementData.drCr(st.opening)),
                            ('Debit', st.debit == null ? '-' : formatInr(st.debit!).replaceFirst('₹ ', '')),
                            ('Credit', st.credit == null ? '-' : formatInr(st.credit!).replaceFirst('₹ ', '')),
                          ],
                        ),
                        if (entries.isNotEmpty) SectionTitle('Transactions', count: entries.length),
                        for (final e in entries) _entryCard(context, e),
                        if (entries.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: EmptyView(message: 'No transactions in this period'),
                          ),
                      ],
                    ),
                  ),
                  if (entries.isNotEmpty)
                    TotalsBar(
                      count: entries.length,
                      countLabel: 'entries',
                      extra: [if (st.closingLabel != null) 'Closing: ₹ ${st.closingLabel}'],
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _entryCard(BuildContext context, StatementLine e) {
    final debit = e.debit ?? Decimal.zero;
    final isDebit = debit > Decimal.zero;
    final amount = isDebit ? debit : (e.credit ?? Decimal.zero);
    return AmountCard(
      title: e.particulars.isEmpty ? '-' : e.particulars,
      amount: '${formatInr(amount)} ${isDebit ? 'Dr' : 'Cr'}',
      amountColor: isDebit ? null : Accents.green,
      details: [
        displayDate(e.date),
        [voucherTypeLabel(e.type), e.number ?? ''].where((x) => x.isNotEmpty).join(' '),
        if (e.narration != null && e.narration!.isNotEmpty) e.narration!,
      ],
      footer: [
        if (e.balance != null)
          Text(
            'Balance ${e.balance}',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AristoColors.muted),
          ),
      ],
      onTap: e.voucherId == null ? null : () => context.push('/vouchers/${voucherRouteKey(e.type)}/${e.voucherId}'),
    );
  }
}
