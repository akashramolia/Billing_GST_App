/// Report definitions. Column keys follow the web repo report docs (modules 16/17).
/// When the API sends `meta.columns`, those win; unknown rows fall back to their own keys.
enum ColType { text, date, money, qty, pct, int, drcr }

class ReportColumn {
  const ReportColumn(this.key, this.label, [this.type = ColType.text]);
  final String key;
  final String label;
  final ColType type;

  bool get numeric => type != ColType.text && type != ColType.date;
}

enum ReportFilter { dateRange, asOn, party, customer, supplier, product, category, ledger, group, cashBank }

class ReportDef {
  const ReportDef({
    required this.key,
    required this.title,
    required this.section,
    required this.columns,
    this.filters = const [ReportFilter.dateRange],
    this.groupBy = const [],
    this.launch = true,
    this.tabs = const [],
    this.statement = false,
  });

  final String key;
  final String title;
  final String section;
  final List<ReportColumn> columns;
  final List<ReportFilter> filters;

  /// (value, label) options for `group_by`.
  final List<(String, String)> groupBy;

  /// (param value, label) tabs, sent as `side` (e.g. output/input for GST).
  final List<(String, String)> tabs;
  final bool launch;

  /// P&L / Balance Sheet drawn as a Tally or Miracle T statement (APP-RPT-10).
  final bool statement;
}

const _taxCols = [
  ReportColumn('taxable', 'Taxable', ColType.money),
  ReportColumn('cgst', 'CGST', ColType.money),
  ReportColumn('sgst', 'SGST', ColType.money),
  ReportColumn('igst', 'IGST', ColType.money),
];

const kBillingSection = 'Billing & GST';
const kStockSection = 'Stock';
const kAccountsSection = 'Accounts';
const kRegistersSection = 'Registers';

const kReports = <ReportDef>[
  ReportDef(
    key: 'sales-register',
    title: 'Sales register',
    section: kBillingSection,
    groupBy: [('none', 'Date-wise'), ('day', 'Daily'), ('month', 'Monthly'), ('year', 'Yearly')],
    filters: [ReportFilter.dateRange, ReportFilter.customer],
    columns: [
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('voucher_number', 'Invoice no.'),
      ReportColumn('party_name', 'Party'),
      ReportColumn('gstin', 'GSTIN'),
      ..._taxCols,
      ReportColumn('round_off', 'Round off', ColType.money),
      ReportColumn('total', 'Total', ColType.money),
    ],
  ),
  ReportDef(
    key: 'sales-register-customer',
    title: 'Customer-wise sales',
    section: kBillingSection,
    columns: [
      ReportColumn('party_name', 'Customer'),
      ReportColumn('invoices', 'Invoices', ColType.int),
      ReportColumn('qty', 'Qty', ColType.qty),
      ..._taxCols,
      ReportColumn('total', 'Total', ColType.money),
    ],
  ),
  ReportDef(
    key: 'sales-register-product',
    title: 'Product-wise sales',
    section: kBillingSection,
    filters: [ReportFilter.dateRange, ReportFilter.category],
    columns: [
      ReportColumn('product_name', 'Product'),
      ReportColumn('hsn_sac', 'HSN/SAC'),
      ReportColumn('qty', 'Qty', ColType.qty),
      ReportColumn('unit', 'Unit'),
      ..._taxCols,
      ReportColumn('total', 'Total', ColType.money),
    ],
  ),
  ReportDef(
    key: 'sales-summary-monthly',
    title: 'Monthly sales summary',
    section: kBillingSection,
    filters: [],
    columns: [
      ReportColumn('month', 'Month'),
      ReportColumn('invoices', 'Invoices', ColType.int),
      ReportColumn('qty', 'Qty', ColType.qty),
      ..._taxCols,
      ReportColumn('total_gst', 'Total GST', ColType.money),
      ReportColumn('total', 'Invoice amount', ColType.money),
    ],
  ),
  ReportDef(
    key: 'gst-rate-wise',
    title: 'GST rate-wise report',
    section: kBillingSection,
    tabs: [('output', 'Sales (output)'), ('input', 'Purchases (input)')],
    columns: [
      ReportColumn('gst_rate', 'GST rate', ColType.pct),
      ..._taxCols,
      ReportColumn('total_gst', 'Total GST', ColType.money),
      ReportColumn('total', 'Invoice value', ColType.money),
    ],
  ),
  ReportDef(
    key: 'hsn-summary',
    title: 'HSN summary',
    section: kBillingSection,
    launch: false,
    columns: [
      ReportColumn('hsn_sac', 'HSN/SAC'),
      ReportColumn('description', 'Description'),
      ReportColumn('uqc', 'UQC'),
      ReportColumn('qty', 'Qty', ColType.qty),
      ..._taxCols,
    ],
  ),
  ReportDef(
    key: 'purchase-register',
    title: 'Purchase register',
    section: kBillingSection,
    filters: [ReportFilter.dateRange, ReportFilter.supplier],
    columns: [
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('voucher_number', 'Voucher no.'),
      ReportColumn('bill_no', 'Bill no.'),
      ReportColumn('party_name', 'Supplier'),
      ReportColumn('gstin', 'GSTIN'),
      ..._taxCols,
      ReportColumn('total', 'Total', ColType.money),
    ],
  ),
  ReportDef(
    key: 'outstanding-customer',
    title: 'Customer outstanding',
    section: kBillingSection,
    filters: [ReportFilter.asOn, ReportFilter.customer],
    columns: [
      ReportColumn('party_name', 'Customer'),
      ReportColumn('opening', 'Opening', ColType.money),
      ReportColumn('billed', 'Billed', ColType.money),
      ReportColumn('received', 'Received', ColType.money),
      ReportColumn('credit_notes', 'Credit notes', ColType.money),
      ReportColumn('balance', 'Balance', ColType.money),
      ReportColumn('age_0_30', '0-30', ColType.money),
      ReportColumn('age_31_60', '31-60', ColType.money),
      ReportColumn('age_61_90', '61-90', ColType.money),
      ReportColumn('age_90_plus', '90+', ColType.money),
    ],
  ),
  ReportDef(
    key: 'outstanding-supplier',
    title: 'Supplier outstanding',
    section: kBillingSection,
    filters: [ReportFilter.asOn, ReportFilter.supplier],
    columns: [
      ReportColumn('party_name', 'Supplier'),
      ReportColumn('opening', 'Opening', ColType.money),
      ReportColumn('billed', 'Billed', ColType.money),
      ReportColumn('paid', 'Paid', ColType.money),
      ReportColumn('debit_notes', 'Debit notes', ColType.money),
      ReportColumn('balance', 'Balance', ColType.money),
      ReportColumn('age_0_30', '0-30', ColType.money),
      ReportColumn('age_31_60', '31-60', ColType.money),
      ReportColumn('age_61_90', '61-90', ColType.money),
      ReportColumn('age_90_plus', '90+', ColType.money),
    ],
  ),
  ReportDef(
    key: 'pl-summary',
    title: 'Profit & loss summary',
    section: kBillingSection,
    launch: false,
    statement: true,
    columns: [ReportColumn('particulars', 'Particulars'), ReportColumn('amount', 'Amount', ColType.money)],
  ),
  // Stock
  ReportDef(
    key: 'stock-current',
    title: 'Current stock',
    section: kStockSection,
    filters: [ReportFilter.asOn, ReportFilter.category],
    columns: [
      ReportColumn('product_name', 'Product'),
      ReportColumn('category', 'Category'),
      ReportColumn('unit', 'Unit'),
      ReportColumn('qty', 'Qty', ColType.qty),
      ReportColumn('value', 'Value (FIFO)', ColType.money),
      ReportColumn('min_stock_alert', 'Min alert', ColType.qty),
    ],
  ),
  ReportDef(
    key: 'stock-register',
    title: 'Stock register',
    section: kStockSection,
    launch: false,
    filters: [ReportFilter.dateRange, ReportFilter.product],
    columns: [
      ReportColumn('product_name', 'Product'),
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('voucher_number', 'Voucher'),
      ReportColumn('qty_in', 'In', ColType.qty),
      ReportColumn('qty_out', 'Out', ColType.qty),
      ReportColumn('balance_qty', 'Balance', ColType.qty),
      ReportColumn('value', 'Value', ColType.money),
    ],
  ),
  ReportDef(
    key: 'quantity-product',
    title: 'Product-wise quantity sold',
    section: kStockSection,
    launch: false,
    filters: [ReportFilter.dateRange, ReportFilter.category],
    columns: [
      ReportColumn('product_name', 'Product'),
      ReportColumn('qty_sold', 'Sold', ColType.qty),
      ReportColumn('qty_returned', 'Returned', ColType.qty),
      ReportColumn('qty_net', 'Net', ColType.qty),
    ],
  ),
  ReportDef(
    key: 'quantity-monthly',
    title: 'Monthly quantity sold',
    section: kStockSection,
    launch: false,
    filters: [ReportFilter.product],
    columns: [ReportColumn('month', 'Month'), ReportColumn('qty', 'Qty', ColType.qty)],
  ),
  ReportDef(
    key: 'quantity-category',
    title: 'Category-wise quantity sold',
    section: kStockSection,
    launch: false,
    columns: [
      ReportColumn('category', 'Category'),
      ReportColumn('qty', 'Qty', ColType.qty),
      ReportColumn('value', 'Value', ColType.money),
    ],
  ),
  ReportDef(
    key: 'quantity-total',
    title: 'Total quantity sold',
    section: kStockSection,
    launch: false,
    columns: [ReportColumn('unit', 'Unit'), ReportColumn('qty', 'Qty', ColType.qty)],
  ),
  // Accounts
  ReportDef(
    key: 'day-book',
    title: 'Day book',
    section: kAccountsSection,
    columns: [
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('voucher_type', 'Type'),
      ReportColumn('voucher_number', 'No.'),
      ReportColumn('particulars', 'Particulars'),
      ReportColumn('debit', 'Debit', ColType.money),
      ReportColumn('credit', 'Credit', ColType.money),
    ],
  ),
  ReportDef(key: 'cash-book', title: 'Cash book', section: kAccountsSection, columns: _bookCols),
  ReportDef(
    key: 'bank-book',
    title: 'Bank book',
    section: kAccountsSection,
    filters: [ReportFilter.dateRange, ReportFilter.cashBank],
    columns: _bookCols,
  ),
  ReportDef(
    key: 'ledger',
    title: 'Ledger book',
    section: kAccountsSection,
    filters: [ReportFilter.dateRange, ReportFilter.ledger],
    columns: _bookCols,
  ),
  ReportDef(
    key: 'trial-balance',
    title: 'Trial balance',
    section: kAccountsSection,
    filters: [ReportFilter.asOn, ReportFilter.group],
    columns: [
      ReportColumn('name', 'Particulars'),
      ReportColumn('debit', 'Debit', ColType.money),
      ReportColumn('credit', 'Credit', ColType.money),
    ],
  ),
  ReportDef(
    key: 'profit-loss',
    title: 'Profit & loss account',
    section: kAccountsSection,
    statement: true,
    columns: [
      ReportColumn('name', 'Particulars'),
      ReportColumn('amount', 'Amount', ColType.money),
      ReportColumn('side', 'Side'),
    ],
  ),
  ReportDef(
    key: 'balance-sheet',
    title: 'Balance sheet',
    section: kAccountsSection,
    statement: true,
    filters: [ReportFilter.asOn],
    columns: [
      ReportColumn('name', 'Particulars'),
      ReportColumn('amount', 'Amount', ColType.money),
      ReportColumn('side', 'Side'),
    ],
  ),
  ReportDef(
    key: 'group-summary',
    title: 'Group summary',
    section: kAccountsSection,
    launch: false,
    filters: [ReportFilter.dateRange, ReportFilter.group],
    columns: [
      ReportColumn('name', 'Particulars'),
      ReportColumn('opening', 'Opening', ColType.drcr),
      ReportColumn('debit', 'Debit', ColType.money),
      ReportColumn('credit', 'Credit', ColType.money),
      ReportColumn('closing', 'Closing', ColType.drcr),
    ],
  ),
  ReportDef(
    key: 'receivables',
    title: 'Receivables',
    section: kAccountsSection,
    filters: [ReportFilter.asOn, ReportFilter.customer],
    columns: [
      ReportColumn('party_name', 'Customer'),
      ReportColumn('opening', 'Opening', ColType.money),
      ReportColumn('billed', 'Billed', ColType.money),
      ReportColumn('received', 'Received', ColType.money),
      ReportColumn('credit_notes', 'Credit notes', ColType.money),
      ReportColumn('balance', 'Balance', ColType.money),
      ReportColumn('age_0_30', '0-30', ColType.money),
      ReportColumn('age_31_60', '31-60', ColType.money),
      ReportColumn('age_61_90', '61-90', ColType.money),
      ReportColumn('age_90_plus', '90+', ColType.money),
    ],
  ),
  ReportDef(
    key: 'payables',
    title: 'Payables',
    section: kAccountsSection,
    filters: [ReportFilter.asOn, ReportFilter.supplier],
    columns: [
      ReportColumn('party_name', 'Supplier'),
      ReportColumn('opening', 'Opening', ColType.money),
      ReportColumn('billed', 'Billed', ColType.money),
      ReportColumn('paid', 'Paid', ColType.money),
      ReportColumn('debit_notes', 'Debit notes', ColType.money),
      ReportColumn('balance', 'Balance', ColType.money),
      ReportColumn('age_0_30', '0-30', ColType.money),
      ReportColumn('age_31_60', '31-60', ColType.money),
      ReportColumn('age_61_90', '61-90', ColType.money),
      ReportColumn('age_90_plus', '90+', ColType.money),
    ],
  ),
  ReportDef(
    key: 'bill-wise',
    title: 'Bill-wise outstanding',
    section: kAccountsSection,
    launch: false,
    filters: [ReportFilter.asOn, ReportFilter.party],
    columns: [
      ReportColumn('party_name', 'Party'),
      ReportColumn('bill_reference', 'Bill'),
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('due_date', 'Due', ColType.date),
      ReportColumn('pending_amount', 'Pending', ColType.money),
      ReportColumn('overdue_days', 'Overdue days', ColType.int),
    ],
  ),
  ReportDef(
    key: 'gst-output',
    title: 'GST output tax',
    section: kAccountsSection,
    columns: [
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('voucher_number', 'Voucher'),
      ReportColumn('party_name', 'Party'),
      ReportColumn('gstin', 'GSTIN'),
      ..._taxCols,
    ],
  ),
  ReportDef(
    key: 'gst-input',
    title: 'GST input tax',
    section: kAccountsSection,
    columns: [
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('voucher_number', 'Voucher'),
      ReportColumn('party_name', 'Party'),
      ReportColumn('gstin', 'GSTIN'),
      ..._taxCols,
    ],
  ),
  // Registers
  ReportDef(
    key: 'voucher-register',
    title: 'Voucher register',
    section: kRegistersSection,
    launch: false,
    columns: _registerCols,
  ),
  ReportDef(
    key: 'journal-register',
    title: 'Journal register',
    section: kRegistersSection,
    launch: false,
    columns: _registerCols,
  ),
  ReportDef(
    key: 'payment-register',
    title: 'Payment register',
    section: kRegistersSection,
    launch: false,
    columns: _registerCols,
  ),
  ReportDef(
    key: 'receipt-register',
    title: 'Receipt register',
    section: kRegistersSection,
    launch: false,
    columns: _registerCols,
  ),
  ReportDef(
    key: 'credit-note-register',
    title: 'Credit note register',
    section: kRegistersSection,
    launch: false,
    columns: _registerCols,
  ),
  ReportDef(
    key: 'debit-note-register',
    title: 'Debit note register',
    section: kRegistersSection,
    launch: false,
    columns: _registerCols,
  ),
];

const _bookCols = [
  ReportColumn('date', 'Date', ColType.date),
  ReportColumn('particulars', 'Particulars'),
  ReportColumn('voucher_type', 'Type'),
  ReportColumn('voucher_number', 'No.'),
  ReportColumn('debit', 'Debit', ColType.money),
  ReportColumn('credit', 'Credit', ColType.money),
  ReportColumn('balance', 'Balance', ColType.drcr),
];

const _registerCols = [
  ReportColumn('date', 'Date', ColType.date),
  ReportColumn('voucher_number', 'No.'),
  ReportColumn('particulars', 'Particulars'),
  ReportColumn('amount', 'Amount', ColType.money),
  ReportColumn('status', 'Status'),
];

ReportDef? reportByKey(String key) => kReports.where((r) => r.key == key).firstOrNull;
