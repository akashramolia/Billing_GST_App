import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import '../../../core/network/json.dart';

/// Shown when a sales bill is saved without a client (Akash 22 Dec: every sales bill needs one).
const customerRequiredMessage = 'Choose a client for this sales bill.';

enum VoucherType {
  sales('sales', 'sales-invoices', 'Sales invoice', 'Sales invoices'),
  purchase('purchase', 'purchases', 'Purchase', 'Purchases'),
  receipt('receipt', 'receipts', 'Receipt', 'Receipts'),
  payment('payment', 'payments', 'Payment', 'Payments'),
  journal('journal', 'journals', 'Journal', 'Journals'),
  creditNote('credit_note', 'credit-notes', 'Credit note', 'Credit notes'),
  debitNote('debit_note', 'debit-notes', 'Debit note', 'Debit notes');

  const VoucherType(this.key, this.resource, this.label, this.plural);

  /// Route key, e.g. `/vouchers/sales`.
  final String key;

  /// API resource, e.g. `/companies/{c}/sales-invoices`.
  final String resource;
  final String label;
  final String plural;

  static VoucherType? fromKey(String key) => VoucherType.values.where((t) => t.key == key).firstOrNull;

  bool get hasItems => this == sales || this == purchase || this == creditNote || this == debitNote;
  bool get isCashBank => this == receipt || this == payment;

  /// Customer side (sales, credit note) vs supplier side (purchase, debit note).
  bool get isCustomerSide => this == sales || this == creditNote || this == receipt;

  bool get hasCalculate => this == sales || this == purchase || this == creditNote || this == debitNote;
  bool get hasShareLink => this == sales || this == receipt || this == creditNote;

  /// Goods leave stock (block when negative stock is not allowed).
  bool get reducesStock => this == sales || this == debitNote;
}

class VoucherItem {
  VoucherItem({
    this.productId,
    this.productName = '',
    this.description,
    this.hsn,
    Decimal? qty,
    this.unitCode,
    Decimal? rate,
    Decimal? discountPct,
    Decimal? gstRate,
    this.taxable,
    this.cgst,
    this.sgst,
    this.igst,
    this.total,
    this.ledgerId,
    this.ledgerName,
    this.isService = false,
    this.availableStock,
  }) : qty = qty ?? Decimal.one,
       rate = rate ?? Decimal.zero,
       discountPct = discountPct ?? Decimal.zero,
       gstRate = gstRate ?? Decimal.zero;

  int? productId;
  String productName;
  String? description;
  String? hsn;
  Decimal qty;
  String? unitCode;
  Decimal rate;
  Decimal discountPct;
  Decimal gstRate;
  Decimal? taxable;
  Decimal? cgst;
  Decimal? sgst;
  Decimal? igst;
  Decimal? total;

  /// Financial (non-item) notes use a ledger instead of a product.
  int? ledgerId;
  String? ledgerName;
  bool isService;

  /// Stock at the time of picking (for the negative-stock check).
  Decimal? availableStock;

  factory VoucherItem.fromJson(Map<String, dynamic> j) {
    final p = j.mapOrNull('product');
    final l = j.mapOrNull('ledger');
    return VoucherItem(
      productId: j.intOrNull('product_id') ?? p?.intOrNull('id'),
      productName: j.str('product_name', p?.str('name') ?? j.str('ledger_name', l?.str('name') ?? '')),
      description: j.strOrNull('description'),
      hsn: j.strOrNull('hsn_sac') ?? j.strOrNull('hsn_code') ?? p?.strOrNull('hsn_sac'),
      qty: j.decOrNull('qty') ?? Decimal.one,
      unitCode: j.strOrNull('unit') ?? j.strOrNull('unit_code') ?? p?.mapOrNull('unit')?.strOrNull('code'),
      rate: j.dec('rate').let((r) => r == Decimal.zero ? j.dec('amount') : r),
      discountPct: j.dec('discount_pct'),
      gstRate: j.dec('gst_rate'),
      taxable: j.decOrNull('taxable_amount') ?? j.decOrNull('taxable'),
      cgst: j.decOrNull('cgst_amount') ?? j.decOrNull('cgst'),
      sgst: j.decOrNull('sgst_amount') ?? j.decOrNull('sgst'),
      igst: j.decOrNull('igst_amount') ?? j.decOrNull('igst'),
      total: j.decOrNull('line_total') ?? j.decOrNull('total'),
      ledgerId: j.intOrNull('ledger_id') ?? l?.intOrNull('id'),
      ledgerName: l?.strOrNull('name') ?? j.strOrNull('ledger_name'),
      isService: (p?.strOrNull('type') ?? '') == 'service',
    );
  }

  Map<String, dynamic> toJson({bool financial = false}) => financial
      ? {'ledger_id': ledgerId, 'amount': toApi(rate), 'gst_rate': toApi(gstRate)}
      : {
          'product_id': productId,
          'description': description,
          'qty': toApi(qty, 3),
          'rate': formatRate(rate),
          'discount_pct': toApi(discountPct),
          'gst_rate': toApi(gstRate),
        };

  VoucherItem copy() => VoucherItem(
    productId: productId,
    productName: productName,
    description: description,
    hsn: hsn,
    qty: qty,
    unitCode: unitCode,
    rate: rate,
    discountPct: discountPct,
    gstRate: gstRate,
    ledgerId: ledgerId,
    ledgerName: ledgerName,
    isService: isService,
    availableStock: availableStock,
  );
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

class BillAllocation {
  BillAllocation({required this.type, this.billReferenceId, this.billNo, required this.amount});

  /// `against`, `advance` or `on_account`
  String type;
  int? billReferenceId;
  String? billNo;
  Decimal amount;

  factory BillAllocation.fromJson(Map<String, dynamic> j) => BillAllocation(
    type: j.str('type', 'against'),
    billReferenceId: j.intOrNull('bill_reference_id'),
    billNo: j.strOrNull('bill_no') ?? j.strOrNull('bill_reference'),
    amount: j.dec('amount'),
  );

  Map<String, dynamic> toJson() => {
    'type': type,
    if (billReferenceId != null) 'bill_reference_id': billReferenceId,
    'amount': toApi(amount),
  };
}

class LedgerLine {
  LedgerLine({
    this.isDebit = true,
    this.ledgerId,
    this.ledgerName,
    Decimal? amount,
    this.narration,
    List<BillAllocation>? allocations,
  }) : amount = amount ?? Decimal.zero,
       allocations = allocations ?? [];

  bool isDebit;
  int? ledgerId;
  String? ledgerName;
  Decimal amount;
  String? narration;
  List<BillAllocation> allocations;

  factory LedgerLine.fromJson(Map<String, dynamic> j) {
    final l = j.mapOrNull('ledger');
    final debit = j.decOrNull('debit');
    final credit = j.decOrNull('credit');
    final drcr = j.strOrNull('dr_cr')?.toLowerCase();
    return LedgerLine(
      isDebit: drcr != null ? drcr == 'dr' : (debit != null && debit > Decimal.zero),
      ledgerId: j.intOrNull('ledger_id') ?? l?.intOrNull('id'),
      ledgerName: l?.strOrNull('name') ?? j.strOrNull('ledger_name'),
      amount: j.decOrNull('amount') ?? ((debit ?? Decimal.zero) > Decimal.zero ? debit : credit) ?? Decimal.zero,
      narration: j.strOrNull('narration'),
      allocations: j.listOfMaps('allocations').map(BillAllocation.fromJson).toList(),
    );
  }

  Map<String, dynamic> toJournalJson() => {
    'dr_cr': isDebit ? 'dr' : 'cr',
    'ledger_id': ledgerId,
    'amount': toApi(amount),
    if (narration != null && narration!.isNotEmpty) 'narration': narration,
  };

  Map<String, dynamic> toCashBankJson() => {
    'ledger_id': ledgerId,
    'amount': toApi(amount),
    if (narration != null && narration!.isNotEmpty) 'narration': narration,
    'allocations': allocations.where((a) => a.amount > Decimal.zero).map((a) => a.toJson()).toList(),
  };
}

class Posting {
  const Posting(this.ledgerName, this.debit, this.credit);
  final String ledgerName;
  final Decimal debit;
  final Decimal credit;
  factory Posting.fromJson(Map<String, dynamic> j) =>
      Posting(j.str('ledger_name', j.mapOrNull('ledger')?.str('name') ?? ''), j.dec('debit'), j.dec('credit'));
}

class Voucher {
  Voucher({
    this.id,
    required this.type,
    this.number,
    required this.date,
    this.status = 'posted',
    this.monthLocked = false,
    this.partyLedgerId,
    this.partyName,
    this.partyGstin,
    this.partyStateCode,
    this.partyMobile,
    this.billingName,
    this.billingMobile,
    this.placeOfSupplyStateId,
    this.placeOfSupplyName,
    this.reverseCharge = false,
    this.creditDays,
    this.dueDate,
    this.accountLedgerId,
    this.accountLedgerName,
    this.template,
    this.narration,
    this.billNo,
    this.billDate,
    this.originalVoucherId,
    this.originalNumber,
    this.originalDate,
    this.reason,
    this.financialNote = false,
    List<VoucherItem>? items,
    List<LedgerLine>? lines,
    this.taxable,
    this.cgst,
    this.sgst,
    this.igst,
    this.roundOff,
    this.grandTotal,
    this.isInterState,
    this.amountInWords,
    this.cashBankLedgerId,
    this.cashBankLedgerName,
    this.paymentMode,
    this.referenceNo,
    this.chequeNo,
    this.chequeDate,
    this.cancelReason,
    this.postings = const [],
  }) : items = items ?? [],
       lines = lines ?? [];

  final int? id;
  final VoucherType type;
  final String? number;
  DateTime date;
  final String status;

  /// Dated in a locked month: it can be viewed and printed but not changed (APP-SET-07).
  final bool monthLocked;

  /// Number typed on the form; null or empty lets the server give (or keep) the number (APP-SAL-13).
  String? typedNumber;
  int? partyLedgerId;
  String? partyName;
  String? partyGstin;
  String? partyStateCode;
  String? partyMobile;

  /// Walk-in (cash) sale without a client ledger.
  String? billingName;
  String? billingMobile;
  int? placeOfSupplyStateId;
  String? placeOfSupplyName;
  bool reverseCharge;
  int? creditDays;
  DateTime? dueDate;

  /// Sales ledger (sales/CN) or purchase ledger (purchase/DN).
  int? accountLedgerId;
  String? accountLedgerName;
  String? template;
  String? narration;

  /// Supplier's bill number/date (purchase).
  String? billNo;
  DateTime? billDate;
  int? originalVoucherId;
  String? originalNumber;
  DateTime? originalDate;
  String? reason;
  bool financialNote;
  List<VoucherItem> items;
  List<LedgerLine> lines;
  Decimal? taxable;
  Decimal? cgst;
  Decimal? sgst;
  Decimal? igst;
  Decimal? roundOff;
  Decimal? grandTotal;
  bool? isInterState;
  String? amountInWords;
  int? cashBankLedgerId;
  String? cashBankLedgerName;
  String? paymentMode;
  String? referenceNo;
  String? chequeNo;
  DateTime? chequeDate;
  final String? cancelReason;
  final List<Posting> postings;

  bool get isCancelled => status == 'cancelled';
  bool get isReadOnly => isCancelled || monthLocked;

  Decimal get amount =>
      grandTotal ??
      (type == VoucherType.journal
          ? sum(lines.where((l) => l.isDebit).map((l) => l.amount))
          : sum(lines.map((l) => l.amount)));

  factory Voucher.fromJson(Map<String, dynamic> j, VoucherType fallbackType) {
    final party = j.mapOrNull('party') ?? j.mapOrNull('party_ledger');
    final account =
        j.mapOrNull('main_ledger') ??
        j.mapOrNull('sales_ledger') ??
        j.mapOrNull('purchase_ledger') ??
        j.mapOrNull('account_ledger');
    final cashBank = j.mapOrNull('cash_bank_ledger');
    final pos = j.mapOrNull('place_of_supply');
    final original = j.mapOrNull('original_voucher');
    // `/calculate` returns totals in a nested `totals` map.
    final totals = j.mapOrNull('totals');
    final type =
        VoucherType.fromKey(_normaliseType(j.strOrNull('voucher_type') ?? j.strOrNull('type'))) ?? fallbackType;
    return Voucher(
      id: j.intOrNull('id'),
      type: type,
      number: j.strOrNull('voucher_number') ?? j.strOrNull('number'),
      date: j.dateOrNull('date') ?? DateTime.now(),
      status: j.str('status', 'posted'),
      monthLocked: j.boolOf('month_locked'),
      partyLedgerId: j.intOrNull('party_ledger_id') ?? party?.intOrNull('id'),
      partyName: party?.strOrNull('name') ?? j.strOrNull('party_name'),
      partyGstin: party?.strOrNull('gstin') ?? j.strOrNull('party_gstin'),
      partyStateCode: (party?.strOrNull('state_code') ?? party?.mapOrNull('state')?.strOrNull('code'))?.padLeft(2, '0'),
      partyMobile: party?.strOrNull('mobile'),
      billingName: j.strOrNull('billing_name'),
      billingMobile: j.strOrNull('billing_mobile'),
      placeOfSupplyStateId: j.intOrNull('place_of_supply_state_id') ?? pos?.intOrNull('id'),
      placeOfSupplyName: pos?.strOrNull('name'),
      reverseCharge: j.boolOf('reverse_charge'),
      creditDays: j.intOrNull('credit_days'),
      dueDate: j.dateOrNull('due_date'),
      accountLedgerId:
          j.intOrNull('main_ledger_id') ??
          j.intOrNull('sales_ledger_id') ??
          j.intOrNull('purchase_ledger_id') ??
          account?.intOrNull('id'),
      accountLedgerName: account?.strOrNull('name'),
      template: j.strOrNull('template'),
      narration: j.strOrNull('narration'),
      billNo: type == VoucherType.purchase
          ? j.strOrNull('reference_no') ?? j.strOrNull('bill_no')
          : j.strOrNull('bill_no'),
      billDate: type == VoucherType.purchase ? j.dateOrNull('reference_date') ?? j.dateOrNull('bill_date') : null,
      originalVoucherId: j.intOrNull('original_voucher_id') ?? original?.intOrNull('id'),
      originalNumber: j.strOrNull('original_number') ?? original?.strOrNull('voucher_number'),
      originalDate: j.dateOrNull('original_date') ?? original?.dateOrNull('date'),
      reason: j.strOrNull('reason'),
      financialNote: j.str('note_type') == 'financial',
      items: type.hasItems ? j.listOfMaps('items').map(VoucherItem.fromJson).toList() : [],
      lines: type.hasItems
          ? j.listOfMaps('lines').map(LedgerLine.fromJson).toList()
          : [...j.listOfMaps('items'), ...j.listOfMaps('lines')].map(LedgerLine.fromJson).toList(),
      taxable: j.decOrNull('taxable_total') ?? totals?.decOrNull('taxable'),
      cgst: j.decOrNull('cgst_total') ?? totals?.decOrNull('cgst'),
      sgst: j.decOrNull('sgst_total') ?? totals?.decOrNull('sgst'),
      igst: j.decOrNull('igst_total') ?? totals?.decOrNull('igst'),
      roundOff: j.decOrNull('round_off') ?? totals?.decOrNull('round_off'),
      grandTotal:
          j.decOrNull('grand_total') ??
          totals?.decOrNull('grand_total') ??
          j.decOrNull('amount') ??
          j.decOrNull('total'),
      isInterState: j.containsKey('is_interstate') ? j.boolOf('is_interstate') : null,
      amountInWords: j.strOrNull('amount_in_words'),
      cashBankLedgerId: j.intOrNull('cash_bank_ledger_id') ?? cashBank?.intOrNull('id'),
      cashBankLedgerName: cashBank?.strOrNull('name'),
      paymentMode: j.strOrNull('payment_mode'),
      referenceNo: j.strOrNull('reference_no'),
      chequeNo: j.strOrNull('cheque_no'),
      chequeDate: j.dateOrNull('cheque_date'),
      cancelReason: j.strOrNull('cancel_reason'),
      postings: j.listOfMaps('entries').map(Posting.fromJson).toList(),
    );
  }

  static String _normaliseType(String? t) {
    final s = (t ?? '').toLowerCase().replaceAll('-', '_');
    if (s.startsWith('sale')) return 'sales';
    if (s.startsWith('purchase')) return 'purchase';
    if (s.startsWith('credit')) return 'credit_note';
    if (s.startsWith('debit')) return 'debit_note';
    return s;
  }

  /// Request body for create/update.
  Map<String, dynamic> toRequest({required String clientUuid}) {
    String? d(DateTime? x) => x == null ? null : apiDate(x);
    final number = typedNumber?.trim() ?? '';
    final base = <String, dynamic>{
      'client_uuid': clientUuid,
      if (number.isNotEmpty) 'voucher_number': number,
      'date': apiDate(date),
      'narration': narration ?? '',
    };
    switch (type) {
      case VoucherType.sales:
      case VoucherType.purchase:
      case VoucherType.creditNote:
      case VoucherType.debitNote:
        return {
          ...base,
          'party_ledger_id': partyLedgerId,
          'main_ledger_id': accountLedgerId,
          if (type == VoucherType.sales || type == VoucherType.creditNote)
            'place_of_supply_state_id': placeOfSupplyStateId,
          'reverse_charge': reverseCharge,
          if (type == VoucherType.sales) ...{'credit_days': creditDays, 'template': ?template},
          if (type == VoucherType.sales && partyLedgerId == null) ...{
            'billing_name': billingName,
            'billing_mobile': billingMobile,
          },
          if (type == VoucherType.purchase) ...{'reference_no': billNo, 'reference_date': d(billDate)},
          if (type == VoucherType.creditNote || type == VoucherType.debitNote) ...{
            'original_voucher_id': originalVoucherId,
            'original_number': originalNumber,
            'original_date': d(originalDate),
            'reason': reason,
            'note_type': financialNote ? 'financial' : 'item',
          },
          'items': items.map((i) => i.toJson(financial: financialNote)).toList(),
        };
      case VoucherType.receipt:
      case VoucherType.payment:
        return {
          ...base,
          'cash_bank_ledger_id': cashBankLedgerId,
          'payment_mode': paymentMode,
          'reference_no': referenceNo,
          'cheque_no': chequeNo,
          'cheque_date': d(chequeDate),
          'items': lines.map((l) => l.toCashBankJson()).toList(),
        };
      case VoucherType.journal:
        return {...base, 'items': lines.map((l) => l.toJournalJson()).toList()};
    }
  }
}

/// Modes the API accepts (bank covers NEFT/RTGS/IMPS/card).
const kPaymentModes = ['cash', 'bank', 'upi', 'cheque'];

String paymentModeLabel(String? m) => switch (m) {
  'cash' => 'Cash',
  'bank' => 'Bank transfer / card',
  'upi' => 'UPI',
  'cheque' => 'Cheque',
  'card' => 'Card',
  'neft' => 'NEFT',
  'rtgs' => 'RTGS',
  'imps' => 'IMPS',
  _ => m ?? '',
};

const kCreditNoteReasons = [
  'Sales return',
  'Post-sale discount',
  'Deficiency in service',
  'Correction in invoice',
  'Change in POS',
  'Finalisation of provisional assessment',
  'Others',
];

const kDebitNoteReasons = [
  'Purchase return',
  'Post-purchase discount',
  'Deficiency in service',
  'Correction in invoice',
  'Change in POS',
  'Finalisation of provisional assessment',
  'Others',
];
