import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/bank/presentation/import_statement_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/gst_portal/data/gst_portal.dart';
import '../features/gst_portal/presentation/portal_bills_screen.dart';
import '../features/gst_portal/presentation/portal_logins_screen.dart';
import '../features/masters/presentation/groups_screens.dart';
import '../features/masters/presentation/ledger_form_screen.dart';
import '../features/masters/presentation/ledger_screens.dart';
import '../features/masters/presentation/product_screens.dart';
import '../features/masters/presentation/tax_and_salesmen_screens.dart';
import '../features/reports/data/report_catalog.dart';
import '../features/reports/presentation/report_screen.dart';
import '../features/settings/presentation/account_screens.dart';
import '../features/settings/presentation/backup_screen.dart';
import '../features/settings/presentation/import_screen.dart';
import '../features/settings/presentation/month_lock_screen.dart';
import '../features/settings/presentation/settings_screens.dart';
import '../features/team/presentation/roles_screen.dart';
import '../features/team/presentation/users_screen.dart';
import '../features/vouchers/data/voucher.dart';
import '../features/vouchers/presentation/item_voucher_form.dart';
import '../features/vouchers/presentation/books_xml_export_screen.dart';
import '../features/vouchers/presentation/excel_export_screen.dart';
import '../features/vouchers/presentation/purchase_from_pdf_screen.dart';
import '../features/vouchers/presentation/sales_xml_import_screen.dart';
import '../features/vouchers/presentation/ledger_voucher_form.dart';
import '../features/vouchers/presentation/stock_voucher_form.dart';
import '../features/vouchers/presentation/voucher_detail_screen.dart';
import '../features/vouchers/presentation/voucher_list_screen.dart';

int _id(GoRouterState s, [String key = 'id']) => int.parse(s.pathParameters[key]!);
int? _q(GoRouterState s, String key) => int.tryParse(s.uri.queryParameters[key] ?? '');

List<RouteBase> _ledgerRoutes(LedgerMode mode) => [
  GoRoute(
    path: '/${mode.resource}',
    builder: (_, s) =>
        LedgerListScreen(mode: mode, groupId: _q(s, 'group_id'), groupName: s.uri.queryParameters['group_name']),
  ),
  GoRoute(
    path: '/${mode.resource}/new',
    builder: (_, _) => LedgerFormScreen(mode: mode),
  ),
  GoRoute(
    path: '/${mode.resource}/:id',
    builder: (_, s) => LedgerDetailScreen(mode: mode, id: _id(s)),
  ),
  GoRoute(
    path: '/${mode.resource}/:id/edit',
    builder: (_, s) => LedgerFormScreen(mode: mode, id: _id(s)),
  ),
];

/// Business routes (masters, vouchers, reports, settings sub-pages).
final List<RouteBase> businessRoutes = [
  // Masters
  GoRoute(path: '/groups', builder: (_, _) => const GroupListScreen()),
  GoRoute(
    path: '/groups/new',
    builder: (_, s) => GroupFormScreen(parentId: _q(s, 'parent')),
  ),
  GoRoute(
    path: '/groups/:id',
    builder: (_, s) => GroupDetailScreen(id: _id(s)),
  ),
  GoRoute(
    path: '/groups/:id/edit',
    builder: (_, s) => GroupFormScreen(id: _id(s)),
  ),
  ..._ledgerRoutes(LedgerMode.ledger),
  ..._ledgerRoutes(LedgerMode.client),
  ..._ledgerRoutes(LedgerMode.supplier),
  GoRoute(
    path: '/products',
    builder: (_, s) => ProductListScreen(lowStockOnly: s.uri.queryParameters['low_stock'] == '1'),
  ),
  GoRoute(path: '/products/new', builder: (_, _) => const ProductFormScreen()),
  GoRoute(
    path: '/products/:id',
    builder: (_, s) => ProductDetailScreen(id: _id(s)),
  ),
  GoRoute(
    path: '/products/:id/edit',
    builder: (_, s) => ProductFormScreen(id: _id(s)),
  ),
  GoRoute(path: '/categories', builder: (_, _) => const CategoryListScreen()),
  GoRoute(path: '/salesmen', builder: (_, _) => const SalesmenScreen()),
  GoRoute(path: '/gst-rates', builder: (_, _) => const GstTaxMastersScreen()),
  // E-way bill and e-invoice
  for (final p in GstPortal.values)
    GoRoute(
      path: '/${p.resource}/:mode',
      builder: (_, s) => PortalBillsScreen(
        key: ValueKey(s.uri.toString()),
        portal: p,
        mode: PortalMode.values.asNameMap()[s.pathParameters['mode']] ?? PortalMode.generate,
      ),
    ),
  // Vouchers
  GoRoute(path: '/purchases/from-pdf', builder: (_, _) => const PurchaseFromPdfScreen()),
  GoRoute(
    path: '/vouchers/:type',
    builder: (_, s) =>
        VoucherListScreen(key: ValueKey(s.uri.toString()), type: _type(s), note: s.uri.queryParameters['note']),
  ),
  GoRoute(
    path: '/vouchers/:type/new',
    builder: (_, s) => _voucherForm(
      _type(s),
      prefill: s.extra as Voucher?,
      partyId: _q(s, 'party_id'),
      note: s.uri.queryParameters['note'],
    ),
  ),
  GoRoute(
    path: '/vouchers/:type/:id',
    builder: (_, s) => VoucherDetailScreen(type: _type(s), id: _id(s)),
  ),
  GoRoute(
    path: '/vouchers/:type/:id/edit',
    builder: (_, s) => _voucherForm(_type(s), id: _id(s)),
  ),
  // Reports
  GoRoute(path: '/bank-book/import', builder: (_, _) => const ImportStatementScreen()),
  GoRoute(
    path: '/reports/:key',
    builder: (_, s) {
      final def = reportByKey(s.pathParameters['key']!);
      return def == null
          ? const Scaffold(body: Center(child: Text('Unknown report')))
          : ReportScreen(def: def, initial: s.uri.queryParameters);
    },
  ),
  // Settings
  GoRoute(path: '/settings/profile', builder: (_, _) => const ProfileScreen()),
  GoRoute(path: '/settings/password', builder: (_, _) => const ChangePasswordScreen()),
  GoRoute(path: '/settings/financial-years', builder: (_, _) => const FinancialYearsScreen()),
  GoRoute(path: '/settings/month-lock', builder: (_, _) => const MonthLockScreen()),
  GoRoute(path: '/settings/numbering', builder: (_, _) => const NumberingScreen()),
  GoRoute(path: '/settings/invoice', builder: (_, _) => const InvoiceSettingsScreen()),
  GoRoute(path: '/settings/gst', builder: (_, _) => const GstSettingsScreen()),
  GoRoute(path: '/settings/import', builder: (_, _) => const ImportScreen()),
  GoRoute(
    path: '/settings/import-sales-xml',
    builder: (_, s) => SalesXmlImportScreen(salesOnly: s.uri.queryParameters['only'] == 'sales'),
  ),
  GoRoute(path: '/settings/export-excel', builder: (_, _) => const ExcelExportScreen()),
  GoRoute(path: '/settings/export-xml', builder: (_, _) => const BooksXmlExportScreen()),
  GoRoute(
    path: '/settings/portal-logins',
    builder: (_, s) => PortalLoginsScreen(service: s.uri.queryParameters['service']),
  ),
  GoRoute(path: '/settings/users', builder: (_, _) => const UsersScreen()),
  GoRoute(path: '/settings/roles', builder: (_, _) => const RolesScreen()),
  GoRoute(
    path: '/settings/backup',
    builder: (_, s) => BackupScreen(only: s.uri.queryParameters['do']),
  ),
];

VoucherType _type(GoRouterState s) => VoucherType.fromKey(s.pathParameters['type']!) ?? VoucherType.sales;

Widget _voucherForm(VoucherType t, {int? id, Voucher? prefill, int? partyId, String? note}) =>
    t == VoucherType.stockJournal
    ? StockVoucherForm(id: id, prefill: prefill)
    : t.hasItems
    ? ItemVoucherForm(type: t, id: id, prefill: prefill, partyId: partyId, note: note)
    : LedgerVoucherForm(type: t, id: id, prefill: prefill, partyId: partyId);

Widget dashboardScreen() => const DashboardScreen();
Widget settingsScreen() => const SettingsScreen();
