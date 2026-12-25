import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/files/pick_file.dart';
import '../../../core/lookups/lookups.dart';
import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';
import '../../masters/data/master_repositories.dart';
import '../../masters/presentation/pickers.dart';
import '../data/purchase_bill.dart';
import '../data/voucher.dart' show VoucherType;

/// Vouchers → Purchase → Purchase bill from PDF (APP-PUR-07, web T-247): choose the supplier's PDF, check what was
/// read, save it as a purchase. All sums and checks come from the server.
class PurchaseFromPdfScreen extends ConsumerStatefulWidget {
  const PurchaseFromPdfScreen({super.key});
  @override
  ConsumerState<PurchaseFromPdfScreen> createState() => _PurchaseFromPdfScreenState();
}

class _PurchaseFromPdfScreenState extends ConsumerState<PurchaseFromPdfScreen> {
  static const _maxBytes = 10 * 1024 * 1024;

  BillDraft? _draft;

  Future<void> _choose() async {
    final file = await pickLocalFile(['pdf']);
    if (file == null || !mounted) return;
    if (await file.length() > _maxBytes) {
      if (mounted) showSnack(context, 'File must be 10 MB or smaller', error: true);
      return;
    }
    if (!mounted) return;
    final draft = await runWithProgress(context, () => ref.read(purchaseBillRepositoryProvider).read(file));
    if (draft != null && mounted) setState(() => _draft = draft);
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return PopScope(
      canPop: draft == null,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirmDialog(
          context,
          title: 'Leave without saving?',
          message: 'This bill is not saved yet.',
          confirmLabel: 'Leave',
          destructive: true,
        );
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: const CompanyAppBar(title: 'Purchase bill from PDF'),
        body: draft == null
            ? ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  const CardSection(
                    "Supplier's bill",
                    padding: EdgeInsets.fromLTRB(14, 12, 14, 12),
                    children: [
                      Text(
                        'Choose the PDF your supplier sent. You see the bill filled in and can correct it before '
                        'anything is saved. Scanned bills and photos cannot be read.',
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: FilledButton.icon(
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Choose PDF'),
                      onPressed: _choose,
                    ),
                  ),
                ],
              )
            : PurchaseBillReview(
                key: ObjectKey(draft),
                draft: draft,
                onAnother: _choose,
                onSaved: (id) => context.pushReplacement('/vouchers/purchase/$id'),
              ),
      ),
    );
  }
}

/// The bill as it was read: head, lines, totals and what to look at, all of it editable.
class PurchaseBillReview extends ConsumerStatefulWidget {
  const PurchaseBillReview({super.key, required this.draft, required this.onAnother, required this.onSaved});
  final BillDraft draft;
  final VoidCallback onAnother;
  final ValueChanged<int> onSaved;

  @override
  ConsumerState<PurchaseBillReview> createState() => _PurchaseBillReviewState();
}

class _PurchaseBillReviewState extends ConsumerState<PurchaseBillReview> {
  final _form = GlobalKey<FormState>();
  late final _supplier = TextEditingController(text: _draft.supplierName);
  late final _gstin = TextEditingController(text: _draft.gstin);
  late final _billNo = TextEditingController(text: _draft.billNo);
  Timer? _wait;
  BillCheck? _check;
  Object? _checkError;

  /// Goes up with every change, so that an answer about an older draft is not shown.
  int _version = 0;
  bool _checking = false;

  BillDraft get _draft => widget.draft;
  PurchaseBillRepository get _repo => ref.read(purchaseBillRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _runCheck();
  }

  @override
  void dispose() {
    _wait?.cancel();
    for (final c in [_supplier, _gstin, _billNo]) {
      c.dispose();
    }
    super.dispose();
  }

  void _changed(VoidCallback change, {bool typing = false}) {
    setState(() {
      change();
      _version++;
      _checking = true;
    });
    _wait?.cancel();
    if (typing) {
      _wait = Timer(const Duration(milliseconds: 600), _runCheck);
    } else {
      _runCheck();
    }
  }

  Future<void> _runCheck() async {
    _wait?.cancel();
    final version = _version;
    setState(() {
      _checking = true;
      _checkError = null;
    });
    try {
      final check = await _repo.check(_draft);
      if (mounted && version == _version) setState(() => _check = check);
    } catch (e) {
      if (mounted && version == _version) setState(() => _checkError = e);
    } finally {
      if (mounted && version == _version) setState(() => _checking = false);
    }
  }

  Future<void> _pickSupplier() async {
    final s = await pickParty(context, ref, customer: false);
    if (s == null || !mounted) return;
    _supplier.text = s.name;
    _changed(() => _draft.setSupplier('name', s.name));
  }

  Future<void> _editLine([int? index]) async {
    final edited = await showModalBottomSheet<BillLineEdit>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BillLineEditor(line: index == null ? null : _draft.lines[index]),
    );
    if (edited == null || !mounted) return;
    _changed(() {
      if (index == null) {
        _draft.lines.add(edited.line!);
      } else if (edited.line == null) {
        _draft.lines.removeAt(index);
      } else {
        _draft.lines[index] = edited.line!;
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await runWithProgress(context, () => _repo.save(_draft));
    if (!mounted) return;
    if (saved?.id == null) {
      _runCheck(); // shows why, for example a bill that was entered meanwhile
      return;
    }
    showSnack(context, 'Purchase ${saved!.number ?? ''} saved');
    widget.onSaved(saved.id!);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    final check = _check;
    final lineChecks = _checking ? const <Map<String, dynamic>>[] : check?.lines ?? const [];
    final totals = check?.totals ?? const <String, dynamic>{};
    final canSave = !_checking && _checkError == null && check != null && check.problems.isEmpty;
    String? money(String key, {bool zero = false}) {
      final v = totals.decOrNull(key);
      return v == null || (!zero && v == Decimal.zero) ? null : formatInr(v);
    }

    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (check != null)
            for (final (texts, color, icon) in [
              (check.problems, Accents.red, Icons.error_outline),
              (check.warnings, AristoColors.orange, Icons.info_outline),
            ])
              if (texts.isNotEmpty)
                OutlineCard(
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  borderColor: color,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final text in texts)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(icon, size: 18, color: color),
                              const SizedBox(width: 8),
                              Expanded(child: Text(text)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
          if (check?.voucherId != null)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextButton(
                  onPressed: () => context.push('/vouchers/purchase/${check!.voucherId}'),
                  child: const Text('Open the saved bill'),
                ),
              ),
            ),
          CardSection(
            'Bill',
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            children: [
              AppTextField(
                controller: _supplier,
                label: 'Supplier',
                required: true,
                maxLength: 150,
                suffixIcon: IconButton(
                  tooltip: 'Choose a saved supplier',
                  icon: const Icon(Icons.arrow_drop_down),
                  onPressed: _pickSupplier,
                ),
                onChanged: (v) => _changed(() => _draft.setSupplier('name', v), typing: true),
              ),
              if (!_checking && check != null && check.supplierId == null && _draft.supplierName.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('New supplier: added when you save', style: muted),
                ),
              AppTextField(
                controller: _gstin,
                label: 'Supplier GSTIN',
                upperCase: true,
                maxLength: 15,
                onChanged: (v) => _changed(() => _draft.setSupplier('gstin', v), typing: true),
              ),
              AppTextField(
                controller: _billNo,
                label: 'Supplier bill no.',
                required: true,
                maxLength: 50,
                onChanged: (v) => _changed(() => _draft.raw['bill_no'] = v.trim(), typing: true),
              ),
              DateField(
                label: 'Bill date',
                value: _draft.billDate,
                clearable: true,
                onChanged: (d) => _changed(() => _draft.setDate('bill_date', d)),
              ),
              DateField(
                label: 'Purchase date',
                value: _draft.date,
                required: true,
                clearable: true,
                onChanged: (d) => _changed(() => _draft.setDate('date', d)),
              ),
            ],
          ),
          SectionTitle(
            'Items',
            count: _draft.lines.length,
            trailing: TextButton.icon(
              onPressed: _editLine,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add line'),
            ),
          ),
          for (final (i, line) in _draft.lines.indexed)
            AmountCard(
              title: line.isCharge
                  ? [
                      line.ledger,
                      if (i < lineChecks.length) lineChecks[i].str('ledger_name'),
                      line.billName,
                    ].firstWhere((n) => n.isNotEmpty, orElse: () => 'Charge')
                  : line.name.isEmpty
                  ? 'No name'
                  : line.name,
              amount: i < lineChecks.length ? formatInr(lineChecks[i].decOrNull('taxable')) : '',
              details: [
                if (line.isCharge && dec(line.qty) == Decimal.one) '₹ ${line.rate}' else '${line.qty} × ₹ ${line.rate}',
                if (dec(line.discount) != Decimal.zero) 'less ${line.discount}%',
                line.gstRate == null ? 'GST % missing' : 'GST ${line.gstRate}%',
                if (line.hsn.isNotEmpty) 'HSN ${line.hsn}',
              ],
              footer: [
                if (line.billName.isNotEmpty && (line.isCharge || line.billName != line.name))
                  Text('On the bill: ${line.billName}', style: muted),
                if (line.isCharge) const StatusPill('CHARGE', color: AristoColors.orange),
                if (i < lineChecks.length && line.isCharge && lineChecks[i].intOrNull('ledger_id') == null)
                  const StatusPill('NEW LEDGER', color: Accents.green),
                if (i < lineChecks.length && !line.isCharge && lineChecks[i].intOrNull('product_id') == null)
                  const StatusPill('NEW PRODUCT', color: Accents.green),
              ],
              onTap: () => _editLine(i),
            ),
          if (_checkError != null)
            ErrorView(error: _checkError!, onRetry: _runCheck)
          else if (check == null)
            const Padding(padding: EdgeInsets.all(24), child: LoadingView())
          else ...[
            Opacity(
              opacity: _checking ? .4 : 1, // being worked out again
              child: InfoSection(
                'Total',
                color: Accents.green,
                rows: [
                  ('Total qty', totals.strOrNull('qty')),
                  ('Taxable', money('taxable', zero: true)),
                  ('CGST', money('cgst')),
                  ('SGST', money('sgst')),
                  ('IGST', money('igst')),
                  ('Round off', money('round_off')),
                  ('Bill total', money('total', zero: true)),
                  ('Total on the PDF', _draft.printedTotal == null ? null : formatInr(dec(_draft.printedTotal))),
                ],
              ),
            ),
            if (check.matches == true && !_checking)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline, size: 18, color: Accents.green),
                    SizedBox(width: 6),
                    Expanded(child: Text('Same total as the PDF')),
                  ],
                ),
              ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(onPressed: canSave ? _save : null, child: const Text('Save purchase')),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: widget.onAnother, child: const Text('Choose another PDF')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What the line editor gives back: the changed line, or null to remove it.
class BillLineEdit {
  const BillLineEdit(this.line);
  final BillLine? line;
}

/// Bottom sheet for one line of the bill. A name that is not in the products is added on save.
class BillLineEditor extends ConsumerStatefulWidget {
  const BillLineEditor({super.key, this.line});

  /// Null adds a line.
  final BillLine? line;

  @override
  ConsumerState<BillLineEditor> createState() => _BillLineEditorState();
}

class _BillLineEditorState extends ConsumerState<BillLineEditor> {
  final _form = GlobalKey<FormState>();
  late final BillLine _line = widget.line ?? BillLine.empty();
  late final _name = TextEditingController(text: _line.name.isEmpty ? _line.billName : _line.name);
  late final _ledger = TextEditingController(text: _line.ledger);
  late bool _charge = _line.isCharge;
  late final _hsn = TextEditingController(text: _line.hsn);
  late final _qty = TextEditingController(text: _line.qty);
  late final _rate = TextEditingController(text: _line.rate);
  late final _disc = TextEditingController(text: dec(_line.discount) == Decimal.zero ? '' : _line.discount);
  late Decimal? _gst = decOrNull(_line.gstRate);
  late int? _unit = _line.unitId;

  @override
  void dispose() {
    for (final c in [_name, _ledger, _hsn, _qty, _rate, _disc]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickProduct() async {
    final p = await pickProduct(context, ref);
    if (p == null || !mounted) return;
    setState(() {
      _name.text = p.name;
      if (_hsn.text.isEmpty) _hsn.text = p.hsn ?? '';
      _gst ??= p.gstRate; // the rate printed on the bill stays
      _unit = p.unitId ?? _unit;
    });
  }

  Future<void> _pickLedger() async {
    final l = await pickCostLedger(context, ref, VoucherType.purchase);
    if (l != null && mounted) setState(() => _ledger.text = l.name);
  }

  void _done() {
    if (!_form.currentState!.validate()) return;
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    Navigator.pop(
      context,
      BillLineEdit(
        _line.copyWith({
          'name': text(_name),
          if (_charge || _line.isCharge) ...{'charge': _charge, 'ledger': _charge ? text(_ledger) : null},
          'hsn_sac': text(_hsn),
          'qty': text(_qty),
          'rate': text(_rate),
          'discount_pct': text(_disc) ?? '0',
          'gst_rate': _gst == null ? null : formatQty(_gst),
          'unit_id': _unit,
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rates = ratesWith(ref.watch(gstRatesProvider).value ?? kDefaultGstRates, _gst);
    final units = ref.watch(unitsProvider).value ?? const <Unit>[];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.line == null ? 'Add line' : 'Edit line',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (widget.line != null)
                  TextButton.icon(
                    onPressed: () => Navigator.pop(context, const BillLineEdit(null)),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Remove'),
                  ),
              ],
            ),
            if (_line.billName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('On the bill: ${_line.billName}', style: Theme.of(context).textTheme.bodySmall),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Product')),
                  ButtonSegment(value: true, label: Text('Charge')),
                ],
                selected: {_charge},
                onSelectionChanged: (s) => setState(() => _charge = s.first),
              ),
            ),
            if (_charge)
              AppTextField(
                controller: _ledger,
                label: 'Charges ledger',
                hint: 'Empty: the ledger that fits',
                maxLength: 150,
                suffixIcon: IconButton(
                  tooltip: 'Choose a saved ledger',
                  icon: const Icon(Icons.arrow_drop_down),
                  onPressed: _pickLedger,
                ),
              )
            else
              AppTextField(
                controller: _name,
                label: 'Product',
                required: true,
                maxLength: 150,
                suffixIcon: IconButton(
                  tooltip: 'Choose a saved product',
                  icon: const Icon(Icons.arrow_drop_down),
                  onPressed: _pickProduct,
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: NumberField(
                    controller: _qty,
                    label: 'Qty',
                    places: 3,
                    required: true,
                    validator: (v) => (decOrNull(v) ?? Decimal.zero) <= Decimal.zero ? 'More than zero' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: NumberField(controller: _rate, label: 'Rate', places: 4, required: true, prefixText: '₹ '),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: NumberField(
                    controller: _disc,
                    label: 'Discount',
                    suffixText: '%',
                    validator: (v) => (decOrNull(v) ?? Decimal.zero) > d100 ? 'Max 100%' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppDropdown<Decimal>(
                    label: 'GST',
                    value: _gst,
                    items: rates,
                    itemLabel: formatPct,
                    required: true,
                    onChanged: (v) => setState(() => _gst = v),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _hsn,
                    label: 'HSN / SAC',
                    keyboardType: TextInputType.number,
                    validator: (v) => (v ?? '').trim().isEmpty || RegExp(r'^\d{4}(\d{2}(\d{2})?)?$').hasMatch(v!.trim())
                        ? null
                        : '4, 6 or 8 digits',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppDropdown<int>(
                    label: 'Unit',
                    value: _unit,
                    items: [for (final u in units) u.id],
                    itemLabel: (id) => units.firstWhere((u) => u.id == id).code,
                    onChanged: (v) => setState(() => _unit = v),
                  ),
                ),
              ],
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
}
