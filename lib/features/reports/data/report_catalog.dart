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

enum ReportFilter { dateRange, asOn, returnMonth, party, customer, supplier, product, category, ledger, group, bank }

/// A filter with fixed choices, sent as [param]. The first choice is the default and is not sent when its value is empty.
class ReportChoice {
  const ReportChoice(this.param, this.label, this.options);
  final String param;
  final String label;
  final List<(String, String)> options;
}

class ReportDef {
  const ReportDef({
    required this.key,
    required this.title,
    required this.columns,
    this.filters = const [ReportFilter.dateRange],
    this.groupBy = const [],
    this.launch = true,
    this.tabs = const [],
    this.statement = false,
    this.choices = const [],
    this.portalFile = false,
    this.upload,
  });

  final String key;
  final String title;
  final List<ReportColumn> columns;
  final List<ReportFilter> filters;

  /// (value, label) options for `group_by`.
  final List<(String, String)> groupBy;

  /// (param value, label) tabs, sent as `side` (e.g. output/input for GST).
  final List<(String, String)> tabs;
  final bool launch;

  /// Extra filters with fixed choices (GST returns, web module 27).
  final List<ReportChoice> choices;

  /// Can be downloaded as the JSON file for the GST portal.
  final bool portalFile;

  /// `2a` / `2b`: the file from the GST portal is uploaded on this report.
  final String? upload;

  /// P&L / Balance Sheet drawn as a Tally or Miracle T statement (APP-RPT-10).
  final bool statement;
}

const _taxCols = [
  ReportColumn('taxable', 'Taxable', ColType.money),
  ReportColumn('cgst', 'CGST', ColType.money),
  ReportColumn('sgst', 'SGST', ColType.money),
  ReportColumn('igst', 'IGST', ColType.money),
];

/// A block of the reports menu, in the order of the web sidebar (Akash 24 Dec).
class ReportMenuSection {
  const ReportMenuSection(this.heading, this.title, this.keys);

  /// Main heading: Reports, Admin report, GST utility or Financial report.
  final String heading;
  final String title;
  final List<String> keys;
}

const kReportMenu = <ReportMenuSection>[
  ReportMenuSection('Reports', 'Registers', [
    'sales-register',
    'sales-register-product',
    'purchase-register',
    'purchase-register-product',
    'cash-book',
    'bank-book',
    'journal-register',
    'day-book',
    'receipt-register',
    'payment-register',
    'credit-note-register',
    'debit-note-register',
    'voucher-register',
  ]),
  ReportMenuSection('Reports', 'E-way bill and e-invoice', ['eway-bill-register', 'e-invoice-register']),
  ReportMenuSection('Reports', 'Ledgers', ['ledger', 'group-summary']),
  ReportMenuSection('Reports', 'Stock report', [
    'stock-category-register',
    'stock-current',
    'stock-register',
    'hsn-summary',
    'quantity-product',
    'quantity-monthly',
    'quantity-category',
    'quantity-total',
  ]),
  ReportMenuSection('Admin report', 'Sales report', [
    'sales-register-customer',
    'sales-register-product',
    'sales-summary-monthly',
    'sales-register-salesman',
  ]),
  ReportMenuSection('Admin report', 'Purchase report', [
    'purchase-register-supplier',
    'purchase-register-product',
    'purchase-summary-monthly',
  ]),
  ReportMenuSection('Admin report', 'Outstanding report', [
    'outstanding-customer',
    'outstanding-supplier',
    'bill-wise',
  ]),
  ReportMenuSection('GST utility', 'GST returns', ['gstr-1', 'gstr-3b', 'gstr-2a', 'gstr-2b']),
  ReportMenuSection('GST utility', 'GST registers', [
    'gst-itc-register',
    'gst-output-register',
    'gst-rate-wise',
    'gst-input',
  ]),
  ReportMenuSection('Financial report', 'Final accounts', [
    'trial-balance',
    'balance-sheet',
    'profit-loss',
    'pl-summary',
  ]),
];

const kReports = <ReportDef>[
  ReportDef(
    key: 'sales-register',
    title: 'GST sales register',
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
    title: 'Monthly sales',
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
    title: 'GST purchase register',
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
    launch: false,
    statement: true,
    columns: [ReportColumn('particulars', 'Particulars'), ReportColumn('amount', 'Amount', ColType.money)],
  ),
  // Stock
  ReportDef(
    key: 'stock-current',
    title: 'Stock item register',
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
    title: 'Stock movement register',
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
    launch: false,
    filters: [ReportFilter.product],
    columns: [ReportColumn('month', 'Month'), ReportColumn('qty', 'Qty', ColType.qty)],
  ),
  ReportDef(
    key: 'quantity-category',
    title: 'Category-wise quantity sold',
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
    launch: false,
    columns: [ReportColumn('unit', 'Unit'), ReportColumn('qty', 'Qty', ColType.qty)],
  ),
  // Accounts
  ReportDef(
    key: 'day-book',
    title: 'Day book',
    columns: [
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('voucher_type', 'Type'),
      ReportColumn('voucher_number', 'No.'),
      ReportColumn('particulars', 'Particulars'),
      ReportColumn('debit', 'Debit', ColType.money),
      ReportColumn('credit', 'Credit', ColType.money),
    ],
  ),
  ReportDef(key: 'cash-book', title: 'Cash book', columns: _bookCols),
  ReportDef(
    key: 'bank-book',
    title: 'Bank Book',
    filters: [ReportFilter.dateRange, ReportFilter.bank],
    columns: _bookCols,
  ),
  ReportDef(
    key: 'ledger',
    title: 'Ledger book',
    filters: [ReportFilter.dateRange, ReportFilter.ledger],
    columns: _bookCols,
  ),
  ReportDef(
    key: 'trial-balance',
    title: 'Trial balance',
    filters: [ReportFilter.asOn, ReportFilter.group],
    columns: [
      ReportColumn('name', 'Particulars'),
      ReportColumn('debit', 'Debit', ColType.money),
      ReportColumn('credit', 'Credit', ColType.money),
    ],
  ),
  ReportDef(
    key: 'profit-loss',
    title: 'Trading & profit loss',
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
    columns: [
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('voucher_number', 'Voucher'),
      ReportColumn('party_name', 'Party'),
      ReportColumn('gstin', 'GSTIN'),
      ..._taxCols,
    ],
  ),
  // Purchase, GST and stock category reports (web T-238)
  ReportDef(
    key: 'purchase-register-supplier',
    title: 'Supplier-wise purchase',
    filters: [ReportFilter.dateRange],
    columns: [
      ReportColumn('name', 'Supplier'),
      ReportColumn('qty', 'Net qty', ColType.qty),
      ..._taxCols,
      ReportColumn('total', 'Total', ColType.money),
    ],
  ),
  ReportDef(
    key: 'purchase-register-product',
    title: 'Product-wise purchase',
    filters: [ReportFilter.dateRange, ReportFilter.category],
    columns: [
      ReportColumn('name', 'Product'),
      ReportColumn('hsn_sac', 'HSN/SAC'),
      ReportColumn('qty', 'Net qty', ColType.qty),
      ..._taxCols,
      ReportColumn('total', 'Total', ColType.money),
    ],
  ),
  ReportDef(
    key: 'purchase-summary-monthly',
    title: 'Monthly purchase',
    filters: [],
    columns: [
      ReportColumn('month', 'Month'),
      ReportColumn('invoices', 'Bills', ColType.int),
      ReportColumn('qty', 'Qty', ColType.qty),
      ..._taxCols,
      ReportColumn('total_gst', 'Total GST', ColType.money),
      ReportColumn('amount', 'Bill amount', ColType.money),
    ],
  ),
  ReportDef(
    key: 'gst-itc-register',
    title: 'GST ITC register',
    filters: [ReportFilter.dateRange, ReportFilter.supplier],
    columns: [
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('voucher_type', 'Type'),
      ReportColumn('voucher_number', 'Voucher no.'),
      ReportColumn('reference_no', 'Supplier bill no.'),
      ReportColumn('party', 'Supplier'),
      ReportColumn('gstin', 'GSTIN'),
      ..._taxCols,
      ReportColumn('total_gst', 'Total GST', ColType.money),
    ],
  ),
  ReportDef(
    key: 'gst-output-register',
    title: 'GST output register',
    filters: [ReportFilter.dateRange, ReportFilter.customer],
    columns: [
      ReportColumn('date', 'Date', ColType.date),
      ReportColumn('voucher_type', 'Type'),
      ReportColumn('voucher_number', 'Voucher no.'),
      ReportColumn('party', 'Customer'),
      ReportColumn('gstin', 'GSTIN'),
      ..._taxCols,
      ReportColumn('total_gst', 'Total GST', ColType.money),
    ],
  ),
  ReportDef(
    key: 'stock-category-register',
    title: 'Stock categories register',
    filters: [ReportFilter.dateRange, ReportFilter.category],
    columns: [
      ReportColumn('name', 'Category'),
      ReportColumn('products', 'Products', ColType.int),
      ReportColumn('opening_qty', 'Opening qty', ColType.qty),
      ReportColumn('in_qty', 'In', ColType.qty),
      ReportColumn('out_qty', 'Out', ColType.qty),
      ReportColumn('qty', 'Closing qty', ColType.qty),
      ReportColumn('opening_value', 'Opening value', ColType.money),
      ReportColumn('value', 'Closing value (FIFO)', ColType.money),
    ],
  ),
  ReportDef(
    key: 'sales-register-salesman',
    title: 'Salesman-wise sales',
    columns: [
      ReportColumn('name', 'Salesman'),
      ReportColumn('qty', 'Net qty', ColType.qty),
      ..._taxCols,
      ReportColumn('total', 'Total', ColType.money),
    ],
  ),
  // GST returns (web T-243)
  ReportDef(
    key: 'gstr-1',
    title: 'GSTR-1',
    filters: [ReportFilter.returnMonth],
    choices: [
      ReportChoice('return_type', 'Return', [
        ('monthly', 'Monthly'),
        ('iff', 'IFF'),
        ('quarterly', 'Quarterly'),
        ('quarterly_iff', 'Quarterly after IFF'),
      ]),
      ReportChoice('return_table', 'Table', [
        ('', 'Summary'),
        ('b2b', 'B2B invoices (4A)'),
        ('b2cl', 'B2C large invoices (5A)'),
        ('b2cs', 'B2C small (7)'),
        ('cdnr', 'Credit notes, registered (9B)'),
        ('cdnur', 'Credit notes, unregistered (9B)'),
        ('nil', 'Nil rated and exempt (8)'),
        ('hsn_b2b', 'HSN summary, B2B (12)'),
        ('hsn_b2c', 'HSN summary, B2C (12)'),
        ('docs', 'Documents issued (13)'),
      ]),
    ],
    portalFile: true,
    columns: [ReportColumn('table', 'Table'), ReportColumn('count', 'Records', ColType.int), ..._taxCols],
  ),
  ReportDef(
    key: 'gstr-3b',
    title: 'GSTR-3B',
    filters: [ReportFilter.returnMonth],
    choices: [
      ReportChoice('return_type', 'Return', [('monthly', 'Monthly'), ('quarterly', 'Quarterly')]),
    ],
    portalFile: true,
    columns: [ReportColumn('name', 'Details'), ReportColumn('table', 'Table'), ..._taxCols],
  ),
  ReportDef(
    key: 'gstr-2a',
    title: 'GSTR-2A',
    filters: [ReportFilter.returnMonth],
    choices: [_matchChoice],
    upload: '2a',
    columns: _portalMatchCols,
  ),
  ReportDef(
    key: 'gstr-2b',
    title: 'GSTR-2B',
    filters: [ReportFilter.returnMonth],
    choices: [_matchChoice],
    upload: '2b',
    columns: _portalMatchCols,
  ),
  // E-way bill and e-invoice (web T-245)
  ReportDef(
    key: 'eway-bill-register',
    title: 'E-way bill register',
    filters: [ReportFilter.dateRange, ReportFilter.party],
    columns: [
      ReportColumn('date', 'Bill date', ColType.date),
      ReportColumn('voucher_number', 'Bill no.'),
      ReportColumn('party', 'Party'),
      ReportColumn('number', 'E-way bill no.'),
      ReportColumn('status', 'Status'),
      ReportColumn('amount', 'Bill amount', ColType.money),
    ],
  ),
  ReportDef(
    key: 'e-invoice-register',
    title: 'E-invoice register',
    filters: [ReportFilter.dateRange, ReportFilter.party],
    columns: [
      ReportColumn('date', 'Bill date', ColType.date),
      ReportColumn('voucher_number', 'Bill no.'),
      ReportColumn('party', 'Party'),
      ReportColumn('irn', 'IRN'),
      ReportColumn('status', 'Status'),
      ReportColumn('amount', 'Bill amount', ColType.money),
    ],
  ),
  // Registers
  ReportDef(key: 'voucher-register', title: 'Voucher register', launch: false, columns: _registerCols),
  ReportDef(key: 'journal-register', title: 'Journal register', launch: false, columns: _registerCols),
  ReportDef(key: 'payment-register', title: 'Payment register', launch: false, columns: _registerCols),
  ReportDef(key: 'receipt-register', title: 'Receipt register', launch: false, columns: _registerCols),
  ReportDef(key: 'credit-note-register', title: 'Credit note register', launch: false, columns: _registerCols),
  ReportDef(key: 'debit-note-register', title: 'Debit note register', launch: false, columns: _registerCols),
];

const _matchChoice = ReportChoice('match', 'Show', [
  ('', 'All bills'),
  ('differs', 'Amount differs'),
  ('not_in_books', 'Not in books'),
  ('not_on_portal', 'Not on portal'),
  ('matched', 'Matched'),
]);

const _portalMatchCols = [
  ReportColumn('supplier', 'Supplier'),
  ReportColumn('status', 'Result'),
  ReportColumn('bill_no', 'Bill no.'),
  ReportColumn('date', 'Date', ColType.date),
  ReportColumn('portal_tax', 'Portal GST', ColType.money),
  ReportColumn('books_tax', 'Books GST', ColType.money),
  ReportColumn('difference', 'Difference', ColType.money),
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
