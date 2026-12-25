import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/gst/gst_calculator.dart';
import '../../../core/lookups/lookups.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/search_picker.dart';
import '../../masters/data/models.dart';
import '../../masters/presentation/pickers.dart';
import '../data/voucher.dart';

/// The line's description after a product is picked: the product's own description, unless the
/// user typed something other than the previous product's description (that text is kept).
String descriptionAfterPick(String current, String? previousProduct, String? picked) {
  final typed = current.trim();
  if (typed.isEmpty || typed == (previousProduct ?? '').trim()) return picked?.trim() ?? '';
  return current;
}

/// Bottom-sheet editor for one item line (product or, for financial notes, ledger).
/// Returns the edited [VoucherItem], or null when cancelled.
Future<VoucherItem?> showLineEditor(
  BuildContext context, {
  required VoucherType type,
  required bool interState,
  required bool financial,
  VoucherItem? initial,
  String? Function(VoucherItem item)? extraValidation,
}) {
  return showModalBottomSheet<VoucherItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _LineEditor(
      type: type,
      interState: interState,
      financial: financial,
      initial: initial,
      extraValidation: extraValidation,
    ),
  );
}

class _LineEditor extends ConsumerStatefulWidget {
  const _LineEditor({
    required this.type,
    required this.interState,
    required this.financial,
    this.initial,
    this.extraValidation,
  });

  final VoucherType type;
  final bool interState;
  final bool financial;
  final VoucherItem? initial;
  final String? Function(VoucherItem item)? extraValidation;

  @override
  ConsumerState<_LineEditor> createState() => _LineEditorState();
}

class _LineEditorState extends ConsumerState<_LineEditor> {
  final _form = GlobalKey<FormState>();
  late final VoucherItem _item = widget.initial?.copy() ?? VoucherItem();
  late final _qty = TextEditingController(text: widget.initial == null ? '1' : formatQty(_item.qty));
  late final _rate = TextEditingController(text: widget.initial == null ? '' : formatRate(_item.rate));
  late final _disc = TextEditingController(
    text: widget.initial == null || _item.discountPct == Decimal.zero ? '' : formatQty(_item.discountPct),
  );
  late final _desc = TextEditingController(text: _item.description ?? '');
  late final _hsn = TextEditingController(text: _item.hsn ?? '');

  /// Line amount after discount, before GST (Akash 22 Dec): typing it works the rate back, e.g. to round the line.
  late final _amount = TextEditingController(text: widget.initial == null ? '' : toApi(_taxableNow()));
  final _amountFocus = FocusNode();

  /// Description of the product picked last, to know whether the field still holds it.
  String? _productDescription;
  String? _error;

  bool get _usePurchaseRate => !widget.type.isSalesSide;

  @override
  void dispose() {
    for (final c in [_qty, _rate, _disc, _desc, _hsn, _amount]) {
      c.dispose();
    }
    _amountFocus.dispose();
    super.dispose();
  }

  void _applyProduct(Product p) {
    setState(() {
      // Fill the product's description (Akash 21 Dec), unless the user already typed their own.
      _desc.text = descriptionAfterPick(_desc.text, _productDescription, p.description);
      _productDescription = p.description;
      _item.productId = p.id;
      _item.productName = p.name;
      _item.hsn = p.hsn;
      _item.unitCode = p.unitCode;
      _item.gstRate = p.gstRate;
      _item.isService = p.isService;
      _item.availableStock = p.currentStock;
      final r = _usePurchaseRate ? p.purchaseRate : p.salesRate;
      if (r != null) {
        // Inclusive rates are converted to exclusive for the line.
        final ex = p.ratesIncludeTax ? round2(divide(r * d100, d100 + p.gstRate)) : r;
        _rate.text = formatRate(ex);
      }
      _refreshAmount();
    });
  }

  /// Taxable amount from what is in the qty, rate and discount fields now.
  Decimal _taxableNow() {
    _sync();
    return const GstCalculator()
        .line(
          GstLineInput(qty: _item.qty, rate: _item.rate, discountPct: _item.discountPct, gstRate: _item.gstRate),
          interState: widget.interState,
        )
        .taxable;
  }

  /// Shows the amount that qty × rate − discount gives (after qty, rate, discount or product change).
  void _refreshAmount() {
    if (widget.financial || _amountFocus.hasFocus) return;
    _amount.text = _rate.text.trim().isEmpty ? '' : toApi(_taxableNow());
  }

  /// The user typed an amount: work the rate back from it. Qty and discount stay as they are.
  void _amountTyped(String v) {
    final amount = decOrNull(v);
    if (amount == null) return;
    _sync();
    final rate = const GstCalculator().rateForTaxable(
      qty: _item.qty,
      taxable: amount,
      discountPct: _item.discountPct,
      gstRate: _item.gstRate,
    );
    if (rate != null) _rate.text = formatRate(rate);
    setState(() {});
  }

  /// Leaving the amount field shows the amount the rate really gives (a large qty can land a paisa or two off).
  void _amountFocusChanged(bool focused) {
    if (focused) return;
    setState(_refreshAmount);
  }

  void _sync() {
    _item.qty = widget.financial ? Decimal.one : (decOrNull(_qty.text) ?? Decimal.zero);
    _item.rate = decOrNull(_rate.text) ?? Decimal.zero;
    _item.discountPct = widget.financial ? Decimal.zero : (decOrNull(_disc.text) ?? Decimal.zero);
    if (widget.type.hasLedgerLines) _item.hsn = _hsn.text.trim().isEmpty ? null : _hsn.text.trim();
    _item.description = _desc.text.trim().isEmpty ? null : _desc.text.trim();
  }

  void _done() {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    _sync();
    if (widget.financial ? _item.ledgerId == null : _item.productId == null) {
      setState(() => _error = widget.financial ? 'Select a ledger' : 'Select a product');
      return;
    }
    if (_item.qty <= Decimal.zero) {
      setState(() => _error = 'Quantity must be more than zero');
      return;
    }
    final extra = widget.extraValidation?.call(_item);
    if (extra != null) {
      setState(() => _error = extra);
      return;
    }
    Navigator.pop(context, _item);
  }

  @override
  Widget build(BuildContext context) {
    _sync();
    final rates = ratesWith(ref.watch(gstRatesProvider).value ?? kDefaultGstRates, _item.gstRate);
    final r = const GstCalculator().line(
      GstLineInput(qty: _item.qty, rate: _item.rate, discountPct: _item.discountPct, gstRate: _item.gstRate),
      interState: widget.interState,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.initial == null ? 'Add line' : 'Edit line', style: Theme.of(context).textTheme.titleMedium),
            if (widget.financial)
              PickerField<String>(
                label: switch (widget.type) {
                  VoucherType.gstExpense => 'Expense ledger',
                  VoucherType.purchase => 'Charges ledger',
                  VoucherType.assetPurchase => 'Fixed asset ledger',
                  _ => 'Ledger',
                },
                required: true,
                value: _item.ledgerName,
                display: (s) => s,
                pick: (c) async {
                  final l = await pickCostLedger(c, ref, widget.type);
                  if (l == null) return null;
                  _item.ledgerId = l.id;
                  _item.ledgerName = l.name;
                  _item.productName = l.name;
                  return l.name;
                },
                onChanged: (_) => setState(() {}),
                helper: ledgerBalanceHelper(ref, _item.ledgerId),
              )
            else
              PickerField<String>(
                label: 'Product',
                required: true,
                value: _item.productId == null ? null : _item.productName,
                display: (s) => s,
                pick: (c) async {
                  final p = await pickProduct(c, ref);
                  if (p == null) return null;
                  _applyProduct(p);
                  return p.name;
                },
                onChanged: (_) {},
                helper: _item.productId == null
                    ? null
                    : [
                        if (_item.hsn != null) 'HSN ${_item.hsn}',
                        if (!_item.isService && _item.availableStock != null)
                          'In stock: ${formatQty(_item.availableStock)} ${_item.unitCode ?? ''}',
                      ].join(' · '),
              ),
            if (!widget.financial)
              Row(
                children: [
                  Expanded(
                    child: NumberField(
                      controller: _qty,
                      label: 'Qty',
                      places: 3,
                      required: true,
                      suffixText: _item.unitCode,
                      onChanged: (_) => setState(_refreshAmount),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: NumberField(
                      controller: _rate,
                      label: 'Rate',
                      places: 4,
                      required: true,
                      prefixText: '₹ ',
                      onChanged: (_) => setState(_refreshAmount),
                    ),
                  ),
                ],
              )
            else
              NumberField(
                controller: _rate,
                label: 'Amount (before tax)',
                required: true,
                prefixText: '₹ ',
                onChanged: (_) => setState(() {}),
              ),
            Row(
              children: [
                if (!widget.financial) ...[
                  Expanded(
                    child: NumberField(
                      controller: _disc,
                      label: 'Discount',
                      suffixText: '%',
                      onChanged: (_) => setState(_refreshAmount),
                      validator: (v) => (decOrNull(v) ?? Decimal.zero) > d100 ? 'Max 100%' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: AppDropdown<Decimal>(
                    label: 'GST',
                    value: rates.where((x) => x == _item.gstRate).firstOrNull,
                    items: rates,
                    itemLabel: formatPct,
                    onChanged: (v) => setState(() => _item.gstRate = v ?? _item.gstRate),
                  ),
                ),
              ],
            ),
            if (!widget.financial)
              Focus(
                focusNode: _amountFocus,
                skipTraversal: true,
                onFocusChange: _amountFocusChanged,
                child: NumberField(
                  controller: _amount,
                  label: 'Amount (before GST)',
                  prefixText: '₹ ',
                  onChanged: _amountTyped,
                ),
              ),
            if (widget.type.hasLedgerLines)
              AppTextField(
                controller: _hsn,
                label: 'HSN / SAC (optional)',
                keyboardType: TextInputType.number,
                validator: (v) => (v ?? '').trim().isEmpty || RegExp(r'^\d{4}(\d{2}(\d{2})?)?$').hasMatch(v!.trim())
                    ? null
                    : '4, 6 or 8 digits',
              ),
            AppTextField(controller: _desc, label: 'Description (optional)', maxLines: 3),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    if (r.discount > Decimal.zero) _row('Discount', '- ${formatInr(r.discount)}'),
                    _row('Taxable', formatInr(r.taxable)),
                    if (widget.interState)
                      _row('IGST ${formatPct(r.gstRate)}', formatInr(r.igst))
                    else ...[
                      _row('CGST ${formatPct(divide(r.gstRate, d2))}', formatInr(r.cgst)),
                      _row('SGST ${formatPct(divide(r.gstRate, d2))}', formatInr(r.sgst)),
                    ],
                    const Divider(),
                    _row('Line total', formatInr(r.total), bold: true),
                  ],
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(onPressed: _done, child: const Text('Done')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String a, String b, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(a, style: bold ? const TextStyle(fontWeight: FontWeight.bold) : null),
        ),
        Text(b, style: bold ? const TextStyle(fontWeight: FontWeight.bold) : null),
      ],
    ),
  );
}
