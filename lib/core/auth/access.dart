import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/vouchers/data/voucher.dart';
import '../context/app_context.dart';
import '../network/json.dart';
import 'session.dart';

/// What the signed-in user may do (APP-USR-01, web T-201). The server checks every request again; this only
/// keeps screens and buttons that would be refused out of the way.
///
/// A need is `area.action` (`sales.create`), [any], [owner], or several joined with `|` of which one is enough.
class Access {
  const Access({required this.isOwner, this.permissions = const {}, this.hidden = const {}, this.roleName});

  /// `is_owner`, `role`, `permissions` and `unavailable`, as sent with the user and with each company.
  /// A server without roles sends no `permissions`: everyone is the owner there.
  factory Access.fromJson(Map<String, dynamic> j) {
    final isOwner = !j.containsKey('permissions') || j.boolOf('is_owner');
    return Access(
      isOwner: isOwner,
      roleName: isOwner ? null : j.mapOrNull('role')?.strOrNull('name'),
      hidden: {
        if (j['unavailable'] case final List<dynamic> keys)
          for (final k in keys) '$k',
      },
      permissions: {
        if (!isOwner)
          for (final e in (j.mapOrNull('permissions') ?? const {}).entries)
            if (e.value is List) e.key: {for (final a in e.value as List) '$a'},
      },
    );
  }

  /// The owner, and any user of a server that has no roles yet.
  static const full = Access(isOwner: true);

  static const any = 'any';
  static const owner = 'owner';

  final bool isOwner;

  /// Role the owner gave this user; null for the owner.
  final String? roleName;

  /// Area → actions, as the API sends them.
  final Map<String, Set<String>> permissions;

  /// Feature keys the server says this account does not have. Their screens are left out without a word;
  /// the app must never say why (Akash, 25 Dec).
  final Set<String> hidden;

  bool has(String? feature) => feature == null || !hidden.contains(feature);

  bool can(String need) =>
      isOwner ||
      need.split('|').any((n) {
        if (n == any) return true;
        final dot = n.indexOf('.');
        return dot > 0 && (permissions[n.substring(0, dot)]?.contains(n.substring(dot + 1)) ?? false);
      });

  /// May the user open this app route? A route without a rule in [routeNeeds] is for the owner only.
  bool canOpen(String route) => can(routeNeeds(route)) && routeFeatures(route).every(has);
}

/// What the user may do in the open company; before one is open, in their own account.
final accessProvider = Provider<Access>((ref) {
  final user = ref.watch(sessionProvider).value;
  if (user == null) return Access.full;
  return ref.watch(appContextProvider).value?.company?.access ?? user.access;
});

/// May the user create a company? That is always in their own account, whatever company is open.
final mayCreateCompanyProvider = Provider<bool>(
  (ref) => ref.watch(sessionProvider).value?.access.canOpen('/companies/new') ?? false,
);

/// Shows [child] only when the user may open [route] or has [need].
class IfAllowed extends ConsumerWidget {
  const IfAllowed(this.need, {super.key, required this.child}) : route = null;
  const IfAllowed.route(this.route, {super.key, required this.child}) : need = null;
  final String? need;
  final String? route;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    return (route != null ? access.canOpen(route!) : access.can(need!)) ? child : const SizedBox.shrink();
  }
}

/// Permission area of a voucher type (web `Permissions::voucherArea`).
String voucherArea(VoucherType t) => switch (t) {
  VoucherType.sales || VoucherType.proforma || VoucherType.deliveryChallan => 'sales',
  VoucherType.purchase || VoucherType.purchaseChallan => 'purchases',
  VoucherType.creditNote || VoucherType.debitNote => 'notes',
  VoucherType.receipt => 'receipts',
  VoucherType.payment => 'payments',
  VoucherType.journal => 'journals',
  VoucherType.gstExpense || VoucherType.assetPurchase => 'expenses',
  VoucherType.stockJournal => 'stock_vouchers',
};

/// Reports of each area (web `Permissions::REPORTS`).
const _reportAreas = {
  'sales_reports': {
    'sales-register',
    'sales-register-customer',
    'sales-register-salesman',
    'sales-register-product',
    'sales-summary-monthly',
    'quantity-product',
    'quantity-monthly',
    'quantity-category',
    'quantity-total',
    'credit-note-register',
  },
  'purchase_reports': {
    'purchase-register',
    'purchase-register-supplier',
    'purchase-register-product',
    'purchase-summary-monthly',
    'debit-note-register',
  },
  'outstanding': {'outstanding-customer', 'outstanding-supplier', 'receivables', 'payables', 'bill-wise'},
  'stock_reports': {'stock-current', 'stock-register', 'stock-category-register'},
  'books': {
    'day-book',
    'cash-book',
    'bank-book',
    'ledger',
    'group-summary',
    'voucher-register',
    'journal-register',
    'payment-register',
    'receipt-register',
  },
  'gst_reports': {
    'gst-rate-wise',
    'hsn-summary',
    'gst-output-register',
    'gst-itc-register',
    'gst-output',
    'gst-input',
    'gstr-1',
    'gstr-3b',
    'gstr-2a',
    'gstr-2b',
  },
  'eway': {'eway-bill-register', 'e-invoice-register'},
  'final_accounts': {'trial-balance', 'profit-loss', 'balance-sheet', 'pl-summary'},
};

String reportNeeds(String key) {
  for (final e in _reportAreas.entries) {
    if (e.value.contains(key)) return '${e.key}.view';
  }
  return Access.owner;
}

/// Features a route needs (web `Features::ALL`), empty for most routes.
List<String> routeFeatures(String route) => switch (Uri.parse(route).pathSegments) {
  ['eway-bills', ...] || ['reports', 'eway-bill-register'] => const ['eway_bill'],
  ['e-invoices', ...] || ['reports', 'e-invoice-register'] => const ['e_invoice'],
  ['purchases', 'from-pdf', ...] => const ['purchase_pdf'],
  ['reports', 'gstr-2a' || 'gstr-2b'] => const ['gst_matching'],
  ['settings', 'import-sales-xml' || 'export-xml'] => const ['xml_transfer'],
  // One screen for the logins of both portals; hidden when the account has neither.
  ['settings', 'portal-logins'] => switch (Uri.parse(route).queryParameters['service']) {
    'eway' => const ['portal_logins', 'eway_bill'],
    'einvoice' => const ['portal_logins', 'e_invoice'],
    _ => const ['portal_logins'],
  },
  ['settings', 'users' || 'roles'] => const ['team'],
  ['companies', 'new'] => const ['create_company'],
  _ => const [],
};

/// The permission that opens an app route.
String routeNeeds(String route) {
  final path = Uri.parse(route).pathSegments;
  final first = path.isEmpty ? '' : path.first;
  final second = path.length > 1 ? path[1] : null;
  String master(String area) => switch (path) {
    [_] => '$area.view',
    [_, 'new'] => '$area.create',
    [_, _] => '$area.view',
    [_, _, 'edit'] => '$area.edit',
    _ => Access.owner,
  };
  return switch (first) {
    '' ||
    'splash' ||
    'login' ||
    'register' ||
    'forgot-password' ||
    'select-company' ||
    'no-access' ||
    'dashboard' ||
    'menu' => Access.any,
    'clients' || 'suppliers' || 'products' || 'ledgers' => master(first),
    'groups' => master('ledgers'),
    'categories' => 'products.view',
    'salesmen' || 'gst-rates' => 'other_masters.view',
    'companies' => switch (path) {
      [_] => Access.any,
      [_, _, 'edit'] => 'company.use',
      _ => Access.owner,
    },
    'purchases' => 'purchases.create',
    'eway-bills' || 'e-invoices' => switch (second) {
      'cancel' => 'eway.delete',
      'print' => 'eway.view',
      _ => 'eway.create',
    },
    'vouchers' => switch (VoucherType.fromKey(second ?? '')) {
      null => second == null ? Access.any : Access.owner,
      final t => switch (path) {
        [_, _, 'new'] => '${voucherArea(t)}.create',
        [_, _, _, 'edit'] => '${voucherArea(t)}.edit',
        _ => '${voucherArea(t)}.view',
      },
    },
    'reports' => second == null ? Access.any : reportNeeds(second),
    'settings' => switch (second) {
      null || 'profile' || 'password' => Access.any,
      'financial-years' || 'month-lock' || 'numbering' || 'invoice' || 'gst' || 'portal-logins' => 'company.use',
      'import' || 'import-sales-xml' => 'import.use',
      // Only the owner restores, which makes a new company.
      'backup' when (Uri.parse(route).queryParameters['do'] ?? '').startsWith('restore') => Access.owner,
      'backup' || 'export-xml' || 'export-excel' => 'backup.use',
      _ => Access.owner,
    },
    _ => Access.owner,
  };
}
