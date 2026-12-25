import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/access.dart';
import '../../../core/lookups/lookups.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/search_picker.dart';
import '../../../core/widgets/states.dart';
import '../../vouchers/data/voucher.dart';
import '../data/master_repositories.dart';
import '../data/models.dart';

Future<IndianState?> pickState(BuildContext context, WidgetRef ref) async {
  final states = await ref.read(statesProvider.future);
  if (!context.mounted) return null;
  return showSearchPicker<IndianState>(
    context,
    title: 'Select state',
    search: (s) async => states.where((x) => x.name.toLowerCase().contains(s.toLowerCase()) || x.code == s).toList(),
    label: (s) => s.name,
    trailing: (s) => Text(s.code),
  );
}

Future<AccountGroup?> pickGroup(BuildContext context, WidgetRef ref, {int? excludeId}) async {
  final tree = await ref.read(groupTreeProvider.future);
  final flat = AccountGroup.flatten(tree).where((e) => e.$1.id != excludeId).toList();
  if (!context.mounted) return null;
  final picked = await showSearchPicker<(AccountGroup, int)>(
    context,
    title: 'Select group',
    search: (s) async => flat.where((e) => e.$1.name.toLowerCase().contains(s.toLowerCase())).toList(),
    label: (e) => '${'   ' * e.$2}${e.$1.name}',
    subtitle: (e) => e.$1.nature.label,
  );
  return picked?.$1;
}

/// Helper text "Balance: ₹ 1,200.00 Dr" for a picked ledger (null while loading / none picked).
String? ledgerBalanceHelper(WidgetRef ref, int? ledgerId) {
  if (ledgerId == null) return null;
  final b = ref.watch(ledgerBalanceProvider(ledgerId));
  return b.when(
    data: (v) => 'Current balance: ${formatInr(v.amount)} ${v.side}',
    loading: () => 'Current balance: …',
    error: (_, _) => null,
  );
}

String ledgerSubtitle(Ledger l) => [
  l.groupName,
  if (l.balance != null) '${formatInr(l.balance!.amount)} ${l.balance!.side}',
].whereType<String>().join(' · ');

Future<Ledger?> pickLedger(
  BuildContext context,
  WidgetRef ref, {
  String title = 'Select ledger',
  Map<String, Object?> filters = const {},
}) {
  return showSearchPicker<Ledger>(
    context,
    title: title,
    search: searchFromPaged(ref.read(ledgerRepositoryProvider).list, filters: filters),
    label: (l) => l.name,
    subtitle: ledgerSubtitle,
  );
}

/// Ledger of a GST line: any ledger for a note without stock, expense ledgers for a GST expense or
/// a charge on a purchase bill, and fixed asset ledgers for a fixed asset (the server checks the same).
Future<Ledger?> pickCostLedger(BuildContext context, WidgetRef ref, VoucherType type) async {
  if (type == VoucherType.assetPurchase) {
    return pickLedger(context, ref, title: 'Select fixed asset ledger', filters: const {'group_key': 'fixed_assets'});
  }
  if (type != VoucherType.gstExpense && type != VoucherType.purchase) return pickLedger(context, ref);
  final List<Ledger> list;
  try {
    list = await ref.read(expenseLedgersProvider.future);
  } catch (e) {
    ref.invalidate(expenseLedgersProvider);
    if (context.mounted) showError(context, e);
    return null;
  }
  if (!context.mounted) return null;
  return showSearchPicker<Ledger>(
    context,
    title: 'Select expense ledger',
    search: (s) async => list.where((l) => l.name.toLowerCase().contains(s.toLowerCase())).toList(),
    label: (l) => l.name,
    subtitle: ledgerSubtitle,
  );
}

/// Picks a client (`customer`) or supplier, with "Add new" quick-create.
Future<Ledger?> pickParty(BuildContext context, WidgetRef ref, {required bool customer}) {
  final repo = ref.read(customer ? clientRepositoryProvider : supplierRepositoryProvider);
  return showSearchPicker<Ledger>(
    context,
    title: customer ? 'Select client' : 'Select supplier',
    search: searchFromPaged(repo.list),
    label: (l) => l.name,
    subtitle: (l) => [
      l.gstin,
      l.stateName,
      l.city,
      if (l.balance != null) '${formatInr(l.balance!.amount)} ${l.balance!.side}',
    ].whereType<String>().join(' · '),
    createLabel: customer ? 'Add new client' : 'Add new supplier',
    onCreate: ref.read(accessProvider).canOpen(customer ? '/clients/new' : '/suppliers/new')
        ? () => context.push<Ledger>(customer ? '/clients/new' : '/suppliers/new')
        : null,
  );
}

Future<Product?> pickProduct(BuildContext context, WidgetRef ref) {
  return showSearchPicker<Product>(
    context,
    title: 'Select product',
    search: searchFromPaged(ref.read(productRepositoryProvider).list, filters: {'active': 1}),
    label: (p) => p.name,
    subtitle: (p) => [
      if (p.description != null && p.description!.trim().isNotEmpty) p.description!.trim(),
      if (p.hsn != null) 'HSN ${p.hsn}',
      'GST ${formatPct(p.gstRate)}',
      if (!p.isService && p.currentStock != null) 'Stock ${formatQty(p.currentStock)} ${p.unitCode ?? ''}',
    ].join(' · '),
    trailing: (p) => p.salesRate == null ? null : Text(formatInr(p.salesRate)),
    createLabel: 'Add new product',
    onCreate: ref.read(accessProvider).canOpen('/products/new') ? () => context.push<Product>('/products/new') : null,
  );
}
