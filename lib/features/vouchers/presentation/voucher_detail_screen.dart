import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/files/file_service.dart';
import '../../../core/lookups/lookups.dart';
import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../../app/theme.dart';
import '../../settings/data/company_settings.dart';
import '../data/voucher.dart';
import '../data/voucher_repository.dart';
import 'pdf_view_screen.dart';

/// Voucher view with Edit · PDF · Share · Print · Duplicate · Cancel (APP-SAL-04..07 etc.).
class VoucherDetailScreen extends ConsumerWidget {
  const VoucherDetailScreen({super.key, required this.type, required this.id});
  final VoucherType type;
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (type, id);
    final value = ref.watch(voucherProvider(key));
    return AsyncView<Voucher>(
      value: value,
      onRetry: () => ref.invalidate(voucherProvider(key)),
      builder: (v) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text('${type.label} ${v.number ?? ''}'),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Details'),
                Tab(text: 'History'),
              ],
            ),
            actions: [
              if (!v.isCancelled)
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit),
                  onPressed: () async {
                    final changed = await context.push<bool>('/vouchers/${type.key}/$id/edit');
                    if (changed == true) ref.invalidate(voucherProvider(key));
                  },
                ),
              _ActionsMenu(voucher: v),
            ],
          ),
          body: TabBarView(
            children: [
              _Details(v: v),
              _History(id: id),
            ],
          ),
          bottomNavigationBar: v.isCancelled ? null : _ShareBar(voucher: v),
        ),
      ),
    );
  }
}

Future<void> _withPdf(
  BuildContext context,
  WidgetRef ref,
  Voucher v,
  Future<void> Function(dynamic file) then, {
  String? format,
  String copy = 'original',
}) async {
  final file = await runWithProgress(
    context,
    () => ref.read(voucherRepositoryProvider).pdf(v, format: format, copy: copy),
  );
  if (file != null && context.mounted) await then(file);
}

/// Design for View / Share / copies: the invoice's own picked design, else the company default
/// (Settings → Invoice design). Only Print offers a different design.
String? _defaultFormat(WidgetRef ref, Voucher v) {
  if (v.type != VoucherType.sales) return null;
  return v.template ?? ref.read(companySettingsProvider).value?.invoiceTemplate;
}

String _shareText(WidgetRef ref, Voucher v) {
  final settings = ref.read(companySettingsProvider).value;
  final tpl = settings?.whatsappTemplate;
  final base = '${v.type.label} ${v.number ?? ''} dated ${displayDate(v.date)} for ${formatInr(v.amount)}';
  if (tpl == null || tpl.isEmpty) return base;
  return tpl
      .replaceAll('{number}', v.number ?? '')
      .replaceAll('{date}', displayDate(v.date))
      .replaceAll('{amount}', formatInr(v.amount))
      .replaceAll('{party}', v.partyName ?? '');
}

class _ShareBar extends ConsumerWidget {
  const _ShareBar({required this.voucher});
  final Voucher voucher;

  Future<String?> _chooseFormat(BuildContext context, WidgetRef ref) async {
    if (voucher.type != VoucherType.sales) return null;
    final templates = await ref.read(invoiceTemplatesProvider.future);
    if (!context.mounted) return null;
    return showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Invoice design')),
            for (final t in templates)
              ListTile(
                title: Text(t.name),
                trailing: t.key == (_defaultFormat(ref, voucher) ?? 'classic') ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(c, t.key),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = voucher;
    ref.watch(companySettingsProvider); // loads the default design used below
    final files = ref.read(fileServiceProvider);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('View'),
              onPressed: () => _withPdf(context, ref, v, (f) async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PdfViewScreen(file: f, title: '${v.type.label} ${v.number ?? ''}'),
                  ),
                );
              }, format: _defaultFormat(ref, v)),
            ),
            TextButton.icon(
              icon: const Icon(Icons.share),
              label: const Text('Share'),
              onPressed: () => _withPdf(
                context,
                ref,
                v,
                (f) => files.share(f, text: _shareText(ref, v)),
                format: _defaultFormat(ref, v),
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.print),
              label: const Text('Print'),
              onPressed: () async {
                final format = await _chooseFormat(context, ref);
                if (!context.mounted) return;
                await _withPdf(context, ref, v, (f) => files.printPdf(f), format: format ?? _defaultFormat(ref, v));
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionsMenu extends ConsumerWidget {
  const _ActionsMenu({required this.voucher});
  final Voucher voucher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = voucher;
    ref.watch(companySettingsProvider);
    final repo = ref.read(voucherRepositoryProvider);
    return PopupMenuButton<String>(
      onSelected: (action) async {
        switch (action) {
          case 'duplicate':
            final copy = await runWithProgress(context, () => repo.duplicate(v.type, v.id!));
            if (copy != null && context.mounted) context.push('/vouchers/${v.type.key}/new', extra: copy);
          case 'link':
            final url = await runWithProgress(context, () => repo.shareLink(v.type, v.id!));
            if (url != null && url.isNotEmpty && context.mounted) {
              await ref.read(fileServiceProvider).shareText('${_shareText(ref, v)}\n$url');
            }
          case 'copies':
            for (final copy in ['duplicate', 'triplicate']) {
              if (!context.mounted) return;
              final ok = await confirmDialog(
                context,
                title: 'Print ${copy.toUpperCase()} copy?',
                message: 'Print the "$copy" copy of this invoice.',
                confirmLabel: 'Print',
              );
              if (!ok || !context.mounted) continue;
              await _withPdf(
                context,
                ref,
                v,
                (f) => ref.read(fileServiceProvider).printPdf(f),
                format: _defaultFormat(ref, v),
                copy: copy,
              );
            }
          case 'receipt':
            context.push(
              '/vouchers/${v.type == VoucherType.sales ? 'receipt' : 'payment'}/new?party_id=${v.partyLedgerId}',
            );
          case 'cancel':
            final reason = await promptText(
              context,
              title: 'Cancel ${v.type.label.toLowerCase()} ${v.number ?? ''}?',
              message:
                  'Its accounting entries and stock movements will stop counting. '
                  'The number stays used and the voucher is kept as "Cancelled". This cannot be undone.',
              label: 'Reason',
              confirmLabel: 'Cancel voucher',
            );
            if (reason == null || !context.mounted) return;
            final done = await runWithProgress(context, () => repo.cancel(v.type, v.id!, reason), success: 'Cancelled');
            if (done != null) ref.invalidate(voucherProvider((v.type, v.id!)));
          case 'delete':
            final ok = await confirmDialog(
              context,
              title: 'Delete ${v.type.label.toLowerCase()} ${v.number ?? ''}?',
              message:
                  'This permanently removes the voucher, its accounting entries and stock movements. '
                  'This cannot be undone. To keep a record instead, use "Cancel voucher".',
              confirmLabel: 'Delete',
              destructive: true,
            );
            if (!ok || !context.mounted) return;
            final deleted = await runWithProgress(
              context,
              () => repo.delete(v.type, v.id!).then((_) => true),
              success: 'Deleted',
            );
            if (deleted == true && context.mounted) context.pop(true);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
        if (v.type.hasShareLink && !v.isCancelled)
          const PopupMenuItem(value: 'link', child: Text('Share link (WhatsApp)')),
        if (v.type == VoucherType.sales && !v.isCancelled)
          const PopupMenuItem(value: 'copies', child: Text('Print duplicate / triplicate')),
        if ((v.type == VoucherType.sales || v.type == VoucherType.purchase) &&
            !v.isCancelled &&
            v.partyLedgerId != null)
          PopupMenuItem(
            value: 'receipt',
            child: Text(v.type == VoucherType.sales ? 'Record receipt' : 'Record payment'),
          ),
        if (!v.isCancelled) const PopupMenuItem(value: 'cancel', child: Text('Cancel voucher')),
        PopupMenuItem(
          value: 'delete',
          child: Text('Delete voucher', style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      ],
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.v});
  final Voucher v;

  /// Who the voucher is with: the party, else (receipt/payment/journal) the ledgers on its lines.
  String get _partyTitle {
    if (v.partyName != null && v.partyName!.isNotEmpty) return v.partyName!;
    final names = v.lines.map((l) => l.ledgerName).whereType<String>().where((n) => n.isNotEmpty).toSet();
    if (names.isNotEmpty && v.type != VoucherType.journal) return names.join(', ');
    return v.cashBankLedgerName ?? v.type.label;
  }

  String? get _partyLabel => switch (v.type) {
    VoucherType.receipt => 'Received from',
    VoucherType.payment => 'Paid to',
    VoucherType.sales || VoucherType.creditNote => 'Customer',
    VoucherType.purchase || VoucherType.debitNote => 'Supplier',
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final inter = v.isInterState ?? (v.igst != null && v.igst! > Decimal.zero);
    final muted = theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    final money = const TextStyle(fontFeatures: [FontFeature.tabularFigures()], fontWeight: FontWeight.w600);
    final allocations = [for (final l in v.lines) ...l.allocations];
    final settle = v.type.isCashBank && allocations.isNotEmpty;
    final payLine = [
      if (v.type.isCashBank && v.cashBankLedgerName != null)
        '${v.type == VoucherType.receipt ? 'Received in' : 'Paid from'} ${v.cashBankLedgerName}',
      if (v.type.isCashBank &&
          v.paymentMode != null &&
          paymentModeLabel(v.paymentMode).toLowerCase() != (v.cashBankLedgerName ?? '').toLowerCase())
        paymentModeLabel(v.paymentMode),
    ].join(' · ');
    // Tally order: debit lines first, then "To …" credit lines.
    final postings = [
      ...v.postings.where((p) => p.debit > Decimal.zero),
      ...v.postings.where((p) => p.debit <= Decimal.zero),
    ];

    return ListView(
      padding: const EdgeInsets.only(top: 12, bottom: 24),
      children: [
        if (v.isCancelled)
          OutlineCard(
            borderColor: Accents.red.withValues(alpha: .45),
            child: Row(
              children: [
                const Icon(Icons.block, color: Accents.red, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    v.cancelReason == null ? 'Cancelled' : 'Cancelled · ${v.cancelReason}',
                    style: const TextStyle(color: Accents.red, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        // Header: type + number + date, who, amount (outlined; colour only on text and the pill).
        OutlineCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusPill(v.type.label.toUpperCase(), color: v.isCancelled ? Accents.red : primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(v.number ?? '', style: muted)),
                  Text(displayDate(v.date), style: muted),
                ],
              ),
              const SizedBox(height: 12),
              if (_partyLabel != null) Text(_partyLabel!, style: muted),
              Text(_partyTitle, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              if (v.partyGstin != null) Text('GSTIN ${v.partyGstin}', style: muted),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatInr(v.amount),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.brightness == Brightness.dark ? primary : AristoColors.navy,
                    decoration: v.isCancelled ? TextDecoration.lineThrough : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (payLine.isNotEmpty) Text(payLine, style: theme.textTheme.bodyMedium),
              if (v.amountInWords != null) ...[const SizedBox(height: 4), Text(v.amountInWords!, style: muted)],
            ],
          ),
        ),
        if (settle) ...[
          SectionTitle('Settled against', color: Accents.green, count: allocations.length),
          OutlineCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                for (final (i, a) in allocations.indexed) ...[
                  if (i > 0) Divider(height: 1, color: outlineColor(context)),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        IconBadge(
                          a.type == 'against' ? Icons.receipt_long : Icons.savings_outlined,
                          color: a.type == 'against' ? Accents.green : AristoColors.orange,
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            a.type == 'against'
                                ? 'Bill ${a.billNo ?? ''}'
                                : (a.type == 'advance' ? 'Advance' : 'On account'),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(formatInr(a.amount), style: money),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (v.items.isNotEmpty) ...[
          SectionTitle('Items', count: v.items.length),
          OutlineCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                for (final (n, i) in v.items.indexed) ...[
                  if (n > 0) Divider(height: 1, color: outlineColor(context)),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(i.productName, style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(
                                [
                                  if (i.hsn != null) 'HSN ${i.hsn}',
                                  if (!v.financialNote)
                                    '${formatQty(i.qty)} ${i.unitCode ?? ''} × ${formatInr(i.rate)}',
                                  if (i.discountPct > Decimal.zero) 'Disc ${formatPct(i.discountPct)}',
                                  'GST ${formatPct(i.gstRate)}',
                                ].join(' · '),
                                style: muted,
                              ),
                            ],
                          ),
                        ),
                        Text(formatInr(i.total ?? i.taxable ?? i.rate), style: money),
                      ],
                    ),
                  ),
                ],
                Divider(height: 1, color: outlineColor(context)),
                const SizedBox(height: 6),
                _row(context, 'Taxable', v.taxable),
                if (inter)
                  _row(context, 'IGST', v.igst)
                else ...[
                  _row(context, 'CGST', v.cgst),
                  _row(context, 'SGST', v.sgst),
                ],
                if (v.roundOff != null && v.roundOff != Decimal.zero) _row(context, 'Round off', v.roundOff),
                _row(context, 'Grand total', v.grandTotal, bold: true),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ],
        if ((v.lines.isNotEmpty && !settle && v.type.isCashBank) || v.type == VoucherType.journal) ...[
          SectionTitle('Entries', count: v.lines.length),
          OutlineCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                for (final (n, l) in v.lines.indexed) ...[
                  if (n > 0) Divider(height: 1, color: outlineColor(context)),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.ledgerName ?? '-', style: const TextStyle(fontWeight: FontWeight.w600)),
                              if (l.narration != null) Text(l.narration!, style: muted),
                            ],
                          ),
                        ),
                        Text(
                          '${formatInr(l.amount)}${v.type == VoucherType.journal ? (l.isDebit ? ' Dr' : ' Cr') : ''}',
                          style: money,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SectionTitle('Details', color: Accents.purple),
        OutlineCard(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(
            children: [
              InfoRow('Number', v.number),
              InfoRow('Date', displayDate(v.date)),
              InfoRow('Place of supply', v.placeOfSupplyName),
              if (v.type.hasItems) InfoRow('Tax type', inter ? 'Inter-state (IGST)' : 'Intra-state (CGST + SGST)'),
              if (v.reverseCharge) const InfoRow('Reverse charge', 'Yes'),
              InfoRow('Due date', v.dueDate == null ? null : displayDate(v.dueDate)),
              InfoRow('Supplier bill', v.billNo == null ? null : '${v.billNo} · ${displayDate(v.billDate)}'),
              InfoRow(
                'Original',
                v.originalNumber == null ? null : '${v.originalNumber} · ${displayDate(v.originalDate)}',
              ),
              InfoRow('Reason', v.reason),
              InfoRow('Account', v.accountLedgerName),
              InfoRow('Mode', v.type.isCashBank ? paymentModeLabel(v.paymentMode) : null),
              InfoRow('Reference', v.referenceNo),
              InfoRow('Cheque', v.chequeNo == null ? null : '${v.chequeNo} · ${displayDate(v.chequeDate)}'),
              InfoRow('Narration', v.narration),
            ],
          ),
        ),
        if (v.postings.isNotEmpty) ...[
          const SectionTitle('Ledger postings', color: AristoColors.orange),
          OutlineCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Text('PARTICULARS', style: _head(context))),
                    SizedBox(
                      width: 92,
                      child: Text('DEBIT', textAlign: TextAlign.end, style: _head(context)),
                    ),
                    SizedBox(
                      width: 92,
                      child: Text('CREDIT', textAlign: TextAlign.end, style: _head(context)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                for (final p in postings)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            p.debit > Decimal.zero ? p.ledgerName : 'To ${p.ledgerName}',
                            style: TextStyle(
                              color: p.debit > Decimal.zero ? null : AristoColors.muted,
                              fontWeight: p.debit > Decimal.zero ? FontWeight.w600 : null,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 92,
                          child: Text(
                            p.debit > Decimal.zero ? formatInr(p.debit, symbol: false) : '',
                            textAlign: TextAlign.end,
                            style: money,
                          ),
                        ),
                        SizedBox(
                          width: 92,
                          child: Text(
                            p.credit > Decimal.zero ? formatInr(p.credit, symbol: false) : '',
                            textAlign: TextAlign.end,
                            style: money,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  TextStyle? _head(BuildContext context) =>
      Theme.of(context).textTheme.labelSmall
          ?.copyWith(color: AristoColors.muted, fontWeight: FontWeight.w700, letterSpacing: .4);

  Widget _row(BuildContext context, String label, Decimal? value, {bool bold = false}) {
    final style = bold ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(formatInr(value), style: style),
        ],
      ),
    );
  }
}

final _historyProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, int>(
  (ref, id) => ref.watch(voucherRepositoryProvider).history(id),
);

class _History extends ConsumerWidget {
  const _History({required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncView<List<Map<String, dynamic>>>(
    value: ref.watch(_historyProvider(id)),
    onRetry: () => ref.invalidate(_historyProvider(id)),
    builder: (rows) => rows.isEmpty
        ? const EmptyView(message: 'No history')
        : ListView.separated(
            itemCount: rows.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (c, i) {
              final r = rows[i];
              final when = r.dateOrNull('created_at')?.toLocal();
              return ListTile(
                leading: Icon(switch (r.str('event', r.str('action'))) {
                  'created' => Icons.add_circle_outline,
                  'updated' => Icons.edit,
                  'cancelled' => Icons.block,
                  _ => Icons.history,
                }),
                title: Text(r.str('event', r.str('action')).toUpperCase()),
                subtitle: Text(
                  [
                    r.strOrNull('user_name') ?? r.mapOrNull('user')?.strOrNull('name'),
                    if (when != null) '${displayDate(when)} ${TimeOfDay.fromDateTime(when).format(c)}',
                  ].whereType<String>().join(' · '),
                ),
              );
            },
          ),
  );
}
