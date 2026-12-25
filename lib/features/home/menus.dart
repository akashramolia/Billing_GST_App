import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// One line of the menu: a screen ([route]) or a heading with [children].
class MenuNode {
  const MenuNode(this.title, String this.route) : children = const [];
  const MenuNode.group(this.title, this.children) : route = null;
  final String title;
  final String? route;
  final List<MenuNode> children;
}

/// One of the main headings, with its own icon and colour (the same as in the web menu).
class MenuHeading {
  const MenuHeading(this.title, this.icon, this.color, this.children);
  final String title;
  final IconData icon;
  final Color color;
  final List<MenuNode> children;
}

/// The company menu, exactly as Akash listed it on 24 Dec: same names, order and levels as the web `PanelMenu`.
/// What is not in that list sits under "Other", so the nine headings hold only the listed items.
const kMenu = [
  MenuHeading('Masters', Icons.layers_outlined, AristoColors.blue, [
    MenuNode('Clients', '/clients'),
    MenuNode('Suppliers', '/suppliers'),
    MenuNode('Ledgers', '/ledgers'),
    MenuNode('Accounting Groups', '/groups'),
    MenuNode('Products', '/products'),
    MenuNode('Product Categories', '/categories'),
    MenuNode('GST Tax Masters', '/gst-rates'),
  ]),
  MenuHeading('Billing', Icons.description_outlined, Color(0xFF0F9D58), [
    MenuNode.group('Sales', [
      MenuNode('Sales Invoice', '/vouchers/sales'),
      MenuNode('Delivery Challan', '/vouchers/delivery_challan'),
      MenuNode('Proforma Invoice', '/vouchers/proforma'),
    ]),
    MenuNode.group('Purchase', [
      MenuNode('Purchase Invoice', '/vouchers/purchase'),
      MenuNode('Purchase Challan', '/vouchers/purchase_challan'),
    ]),
    MenuNode.group('Credit / Debit Note', [
      MenuNode('Credit Note with Stock', '/vouchers/credit_note?note=item'),
      MenuNode('Debit Note with Stock', '/vouchers/debit_note?note=item'),
    ]),
    MenuNode('Stock Voucher', '/vouchers/stock_journal'),
    MenuNode.group('E-Way Bill', [
      MenuNode('Generate E-Way Bill', '/eway-bills/generate'),
      MenuNode('Cancel E-Way Bill', '/eway-bills/cancel'),
      MenuNode('E-Way Bill Register', '/reports/eway-bill-register'),
      MenuNode('Print E-Way Bill', '/eway-bills/print'),
    ]),
    MenuNode.group('E-Invoice', [
      MenuNode('Generate E-Invoice', '/e-invoices/generate'),
      MenuNode('Cancel E-Invoice', '/e-invoices/cancel'),
      MenuNode('E-Invoice Register', '/reports/e-invoice-register'),
    ]),
  ]),
  MenuHeading('Accounting Voucher', Icons.payments_outlined, Color(0xFF7C3AED), [
    MenuNode('Payment Voucher', '/vouchers/payment'),
    MenuNode('Receipt Voucher', '/vouchers/receipt'),
    MenuNode.group('Journals', [
      MenuNode('Journal Voucher', '/vouchers/journal'),
      MenuNode('Credit Note without Stock', '/vouchers/credit_note?note=financial'),
      MenuNode('Debit Note without Stock', '/vouchers/debit_note?note=financial'),
    ]),
  ]),
  MenuHeading('GST Expenses Voucher', Icons.receipt_long_outlined, Color(0xFFD97706), [
    MenuNode('GST Expenses Voucher', '/vouchers/gst_expense'),
    MenuNode('Fixed Asset GST Voucher', '/vouchers/asset_purchase'),
  ]),
  MenuHeading('Reports', Icons.bar_chart, Color(0xFF0891B2), [
    MenuNode.group('Register', [
      MenuNode.group('Sales Register', [
        MenuNode('GST Sales Register', '/reports/sales-register'),
        MenuNode('Product Wise Sales Register', '/reports/sales-register-product'),
      ]),
      MenuNode.group('Purchase Register', [
        MenuNode('GST Purchase Register', '/reports/purchase-register'),
        MenuNode('Product Wise Purchase Register', '/reports/purchase-register-product'),
      ]),
      MenuNode('Cashbook Register', '/reports/cash-book'),
      MenuNode('Bank Book Register', '/reports/bank-book'),
      MenuNode('Journal Register', '/reports/journal-register'),
    ]),
    MenuNode('Ledgers', '/reports/ledger'),
    MenuNode.group('Stock Report', [
      MenuNode('Stock Categories Register', '/reports/stock-category-register'),
      MenuNode('Stock Item Register', '/reports/stock-current'),
      MenuNode('Stock Movement Register', '/reports/stock-register'),
      MenuNode('HSN Summary', '/reports/hsn-summary'),
    ]),
  ]),
  MenuHeading('Admin Report', Icons.insights, Color(0xFFDB2777), [
    MenuNode.group('Sales Report', [
      MenuNode('Customer Wise', '/reports/sales-register-customer'),
      MenuNode('Product Wise', '/reports/sales-register-product'),
      MenuNode('Monthly', '/reports/sales-summary-monthly'),
      MenuNode('Salesmen Wise', '/reports/sales-register-salesman'),
    ]),
    MenuNode.group('Purchase Report', [
      MenuNode('Supplier Wise', '/reports/purchase-register-supplier'),
      MenuNode('Product Wise', '/reports/purchase-register-product'),
      MenuNode('Monthly', '/reports/purchase-summary-monthly'),
    ]),
    MenuNode.group('Outstanding Report', [
      MenuNode('Customer Outstanding', '/reports/outstanding-customer'),
      MenuNode('Supplier Outstanding', '/reports/outstanding-supplier'),
      MenuNode('Bill Wise Outstanding', '/reports/bill-wise'),
    ]),
  ]),
  MenuHeading('GST Utility', Icons.calculate_outlined, Color(0xFFDC2626), [
    MenuNode.group('GSTR 1 Return', [
      MenuNode('GSTR 1 Monthly Return', '/reports/gstr-1'),
      MenuNode('GSTR IFF Return', '/reports/gstr-1?return_type=iff'),
    ]),
    MenuNode('GSTR 3B Return', '/reports/gstr-3b'),
    MenuNode('GSTR 2A Return', '/reports/gstr-2a'),
    MenuNode('GSTR 2B Return', '/reports/gstr-2b'),
    MenuNode('GST ITC Register', '/reports/gst-itc-register'),
    MenuNode('GST Output Register', '/reports/gst-output-register'),
  ]),
  MenuHeading('Financial Report', Icons.balance, Color(0xFF4F46E5), [
    MenuNode('Trial Balance', '/reports/trial-balance'),
    MenuNode('Balance Sheet', '/reports/balance-sheet'),
    MenuNode('Trading & Profit Loss', '/reports/profit-loss'),
  ]),
  MenuHeading('Tools & Utilities', Icons.build_outlined, Color(0xFF0D9488), [
    MenuNode('Invoice and Voucher Numbering', '/settings/numbering'),
    MenuNode.group('Data Import Export', [
      MenuNode('Data Export Excel', '/settings/export-excel'),
      MenuNode('Data Export XML', '/settings/export-xml'),
      MenuNode('Data Import Excel', '/settings/import'),
      MenuNode('Data Import XML', '/settings/import-sales-xml'),
    ]),
    MenuNode.group('Data Backup & Restore', [
      MenuNode('Company Backup', '/settings/backup?do=backup'),
      MenuNode('Yearly Backup', '/settings/backup?do=backup-year'),
      MenuNode('Company Restore', '/settings/backup?do=restore'),
      MenuNode('Yearly Restore', '/settings/backup?do=restore-year'),
    ]),
    MenuNode('E-Way Bill Login User Credential', '/settings/portal-logins?service=eway'),
    MenuNode('E-Invoice Login User Credential', '/settings/portal-logins?service=einvoice'),
  ]),
  MenuHeading('Other', Icons.grid_view_outlined, AristoColors.muted, [
    MenuNode('Salesmen', '/salesmen'),
    MenuNode('Purchase Bill from PDF', '/purchases/from-pdf'),
    MenuNode.group('More Reports', [
      MenuNode('Day Book', '/reports/day-book'),
      MenuNode('Receipt Register', '/reports/receipt-register'),
      MenuNode('Payment Register', '/reports/payment-register'),
      MenuNode('Credit Note Register', '/reports/credit-note-register'),
      MenuNode('Debit Note Register', '/reports/debit-note-register'),
      MenuNode('Voucher Register', '/reports/voucher-register'),
      MenuNode('Group Summary', '/reports/group-summary'),
      MenuNode('Quantity Sold by Product', '/reports/quantity-product'),
      MenuNode('Quantity Sold by Month', '/reports/quantity-monthly'),
      MenuNode('Quantity Sold by Category', '/reports/quantity-category'),
      MenuNode('Quantity Sold in Total', '/reports/quantity-total'),
      MenuNode('GST Rate Wise', '/reports/gst-rate-wise'),
      MenuNode('GST Input Tax', '/reports/gst-input'),
      MenuNode('Profit & Loss Summary', '/reports/pl-summary'),
    ]),
  ]),
];

/// Every screen under [nodes] with the headings above it ("Reports › Register").
Iterable<(String path, MenuNode node)> menuScreens(List<MenuNode> nodes, String path) sync* {
  for (final n in nodes) {
    if (n.route != null) {
      yield (path, n);
    } else {
      yield* menuScreens(n.children, '$path › ${n.title}');
    }
  }
}
