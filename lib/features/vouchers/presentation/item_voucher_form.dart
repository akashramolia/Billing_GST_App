import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/context/app_context.dart';
import '../../../core/gst/gst_calculator.dart';
import '../../../core/lookups/lookups.dart';
import '../../../core/money/money.dart';
import '../../../core/network/paged.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/search_picker.dart';
import '../../../core/widgets/states.dart';
import '../../masters/data/master_repositories.dart';
import '../../masters/data/models.dart';
import '../../masters/presentation/pickers.dart';
import '../../settings/data/company_settings.dart';
import '../data/voucher.dart';
import '../data/voucher_repository.dart';
import 'line_editor.dart';

/// Sales, purchase, credit note and debit note entry (APP-SAL-02/03, PUR-02/03, CDN-01/02).
class ItemVoucherForm extends ConsumerStatefulWidget {
  const ItemVoucherForm({super.key, required this.type, this.id, this.prefill, this.partyId});
  final VoucherType type;
  final int? id;

  /// Unsaved payload from "Duplicate".
  final Voucher? prefill;
  final int? partyId;

  @override
  ConsumerState<ItemVoucherForm> createState() => _ItemVoucherFormState();
}

class _ItemVoucherFormState extends ConsumerState<ItemVoucherForm> {
  final _form = GlobalKey<FormState>();
  final _errors = ServerErrors();
  final _narration = TextEditingController();
  final _billNo = TextEditingController();
  final _billingName = TextEditingController();
  final _billingMobile = TextEditingController();
  final _creditDays = TextEditingController();
  final _origNo = TextEditingController();
  late String _clientUuid = const Uuid().v4();
  late Voucher _v = Voucher(type: widget.type, date: DateTime.now());
  bool _loading = false;
  bool _saving = false;
  bool _dirty = false;
  Object? _loadError;

  VoucherType get t => widget.type;
  bool get _isEdit => widget.id != null;
  bool get _isNote => t == VoucherType.creditNote || t == VoucherType.debitNote;
  bool get _usesPos => t == VoucherType.sales || t == VoucherType.creditNote;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _load();
    } else if (widget.prefill != null) {
      _apply(widget.prefill!);
    } else {
      _initNew();
    }
  }

  @override
  void dispose() {
    for (final c in [_narration, _billNo, _creditDays, _origNo, _billingName, _billingMobile]) {
      c.dispose();
    }
    super.dispose();
  }

  void _apply(Voucher v) {
    _v = v;
    _narration.text = v.narration ?? '';
    _billNo.text = v.billNo ?? '';
    _billingName.text = v.billingName ?? '';
    _billingMobile.text = v.billingMobile ?? '';
    _creditDays.text = v.creditDays?.toString() ?? '';
    _origNo.text = v.originalNumber ?? '';
  }

  Future<void> _initNew() async {
    final settings = await ref.read(companySettingsProvider.future);
    // Null = the company's default design (Settings → Invoice design), applied by the server.
    _v.template = null;
    final fy = ref.read(companyScopeProvider).fy;
    if (!fy.contains(_v.date)) _v.date = fy.endDate.isBefore(DateTime.now()) ? fy.endDate : fy.startDate;
    // Default sales / purchase ledger.
    try {
      final list = await ref.read((_usesPos ? salesLedgersProvider : purchaseLedgersProvider).future);
      final wanted = _usesPos ? settings.defaultSalesLedgerId : settings.defaultPurchaseLedgerId;
      final pick = list.where((l) => l.id == wanted).firstOrNull ?? list.firstOrNull;
      if (pick != null) {
        _v.accountLedgerId = pick.id;
        _v.accountLedgerName = pick.name;
      }
    } catch (_) {}
    if (widget.partyId != null) {
      try {
        final repo = ref.read(t.isCustomerSide ? clientRepositoryProvider : supplierRepositoryProvider);
        await _setParty(await repo.get(widget.partyId!));
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final v = await ref.read(voucherRepositoryProvider).get(t, widget.id!);
      _apply(v);
      _clientUuid = const Uuid().v4();
    } catch (e) {
      _loadError = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _setParty(Ledger l) async {
    _v.partyLedgerId = l.id;
    _v.partyName = l.name;
    _v.partyGstin = l.gstin;
    _v.partyStateCode = l.stateCode;
    _v.partyMobile = l.mobile;
    if (_usesPos) {
      _v.placeOfSupplyStateId = l.stateId;
      _v.placeOfSupplyName = l.stateName;
    }
    if (t == VoucherType.sales && l.creditDays != null && _creditDays.text.isEmpty) {
      _creditDays.text = '${l.creditDays}';
    }
    _dirty = true;
  }

  String? get _companyStateCode => ref.read(appContextProvider).value?.company?.stateCode;

  bool _interState(List<IndianState> states) {
    if (_v.originalVoucherId != null && _v.isInterState != null && _isNote) return _v.isInterState!;
    final other = _usesPos ? stateById(states, _v.placeOfSupplyStateId)?.code : _v.partyStateCode;
    return GstCalculator.isInterState(_companyStateCode, other);
  }

  String? _stockCheck(VoucherItem item, CompanySettings settings, {VoucherItem? replacing}) {
    if (!t.reducesStock || item.isService || item.availableStock == null || settings.allowNegativeStock) return null;
    if (_isNote && _v.financialNote) return null;
    final others = _v.items
        .where((i) => !identical(i, replacing) && i.productId == item.productId)
        .fold(Decimal.zero, (a, i) => a + i.qty);
    final need = others + item.qty;
    if (need > item.availableStock!) {
      return 'Only ${formatQty(item.availableStock)} ${item.unitCode ?? ''} in stock. '
          'Negative stock is turned off for this company (Settings → GST).';
    }
    return null;
  }

  Future<void> _editLine(List<IndianState> states, CompanySettings settings, [int? index]) async {
    final current = index == null ? null : _v.items[index];
    final result = await showLineEditor(
      context,
      type: t,
      interState: _interState(states),
      financial: _isNote && _v.financialNote,
      initial: current,
      extraValidation: (item) => _stockCheck(item, settings, replacing: current),
    );
    if (result == null) return;
    setState(() {
      if (index == null) {
        _v.items.add(result);
      } else {
        _v.items[index] = result;
      }
      _dirty = true;
    });
  }

  Future<void> _pickOriginal() async {
    if (_v.partyLedgerId == null) {
      showSnack(context, 'Select the ${t == VoucherType.creditNote ? 'customer' : 'supplier'} first', error: true);
      return;
    }
    final origType = t == VoucherType.creditNote ? VoucherType.sales : VoucherType.purchase;
    final repo = ref.read(voucherRepositoryProvider);
    final picked = await showSearchPicker<Voucher>(
      context,
      title: 'Original ${origType == VoucherType.sales ? 'invoice' : 'bill'}',
      search: (s) async => (await repo.list(
        origType,
        ListQuery(perPage: 50, search: s, filters: {'party_id': _v.partyLedgerId, 'status': 'posted'}),
      )).items,
      label: (v) => '${v.number ?? ''}${v.billNo == null ? '' : ' (bill ${v.billNo})'}',
      subtitle: (v) => displayDate(v.date),
      trailing: (v) => Text(formatInr(v.amount)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _v.originalVoucherId = picked.id;
      _v.originalNumber = picked.billNo ?? picked.number;
      _v.originalDate = picked.billDate ?? picked.date;
      _origNo.text = _v.originalNumber ?? '';
      _dirty = true;
    });
    final copy = await confirmDialog(
      context,
      title: 'Copy items?',
      message: 'Copy the items from ${picked.number} into this note?',
      confirmLabel: 'Copy',
    );
    if (!copy || !mounted) return;
    final full = await runWithProgress(context, () => repo.get(origType, picked.id!));
    if (full != null && mounted) {
      setState(() {
        _v.isInterState = full.isInterState;
        _v.items = full.items.map((i) => i.copy()).toList();
        if (_usesPos) {
          _v.placeOfSupplyStateId = full.placeOfSupplyStateId;
          _v.placeOfSupplyName = full.placeOfSupplyName;
        }
      });
    }
  }

  Future<void> _save() async {
    _errors.clear();
    if (!_form.currentState!.validate()) {
      setState(() {});
      return;
    }
    if (_v.items.isEmpty) {
      showSnack(context, 'Add at least one line', error: true);
      return;
    }
    _v.narration = _narration.text.trim();
    _v.billNo = _billNo.text.trim();
    _v.billingName = _billingName.text.trim().isEmpty ? null : _billingName.text.trim();
    _v.billingMobile = _billingMobile.text.trim().isEmpty ? null : _billingMobile.text.trim();
    _v.creditDays = int.tryParse(_creditDays.text.trim());
    if (_isNote && _v.originalVoucherId == null) _v.originalNumber = _origNo.text.trim();
    setState(() => _saving = true);
    try {
      final repo = ref.read(voucherRepositoryProvider);
      final saved = _isEdit ? await repo.update(_v, _clientUuid) : await repo.create(_v, _clientUuid);
      if (!mounted) return;
      showSnack(context, '${t.label} ${saved.number ?? ''} saved');
      _dirty = false;
      if (_isEdit) {
        context.pop(true);
      } else {
        context.pushReplacement('/vouchers/${t.key}/${saved.id}');
      }
    } catch (e) {
      if (mounted) {
        final m = _errors.apply(e);
        setState(() {});
        showSnack(context, m, error: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final states = ref.watch(statesProvider);
    final settings = ref.watch(companySettingsProvider).value ?? const CompanySettings({});
    final fy = ref.watch(companyScopeProvider).fy;
    final title =
        '${_isEdit ? 'Edit' : 'New'} ${t.label.toLowerCase()}${_isEdit && _v.number != null ? ' ${_v.number}' : ''}';
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirmDialog(
          context,
          title: 'Discard changes?',
          message: 'Your unsaved changes will be lost.',
          confirmLabel: 'Discard',
          destructive: true,
        );
        if (leave && context.mounted) {
          setState(() => _dirty = false);
          context.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: _loading
            ? const LoadingView()
            : _loadError != null
            ? ErrorView(error: _loadError!, onRetry: _load)
            : AsyncView<List<IndianState>>(
                value: states,
                onRetry: () => ref.invalidate(statesProvider),
                builder: (stateList) => _body(stateList, settings, fy.startDate, fy.endDate),
              ),
        bottomNavigationBar: _loading || _loadError != null ? null : _totalsBar(states.value ?? const [], settings),
      ),
    );
  }

  Widget _body(List<IndianState> stateList, CompanySettings settings, DateTime fyStart, DateTime fyEnd) {
    final inter = _interState(stateList);
    final customer = t.isCustomerSide;
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          DateField(
            label: _isNote ? 'Date' : (t == VoucherType.purchase ? 'Entry date' : 'Invoice date'),
            required: true,
            value: _v.date,
            firstDate: fyStart,
            lastDate: fyEnd,
            onChanged: (d) => setState(() {
              _v.date = d ?? _v.date;
              _dirty = true;
            }),
            serverError: _errors['date'],
          ),
          PickerField<String>(
            label: t == VoucherType.sales ? 'Client (leave empty for a cash sale)' : (customer ? 'Client' : 'Supplier'),
            required: t != VoucherType.sales,
            value: _v.partyName,
            display: (s) => s,
            pick: (c) async {
              final l = await pickParty(c, ref, customer: customer);
              if (l == null) return null;
              await _setParty(l);
              setState(() {});
              return l.name;
            },
            onChanged: (v) {
              if (v == null) {
                setState(() {
                  _v.partyLedgerId = null;
                  _v.partyName = null;
                  _v.partyGstin = null;
                  _dirty = true;
                });
              }
            },
            serverError: _errors['party_ledger_id'],
            helper: [
              if (_v.partyGstin != null) 'GSTIN ${_v.partyGstin}' else if (_v.partyName != null) 'Unregistered',
              ?ledgerBalanceHelper(ref, _v.partyLedgerId),
            ].join(' · '),
          ),
          if (t == VoucherType.sales && _v.partyLedgerId == null) ...[
            AppTextField(
              controller: _billingName,
              label: 'Cash customer name',
              capitalizeWords: true,
              serverError: _errors['billing_name'],
            ),
            AppTextField(
              controller: _billingMobile,
              label: 'Mobile',
              keyboardType: TextInputType.phone,
              serverError: _errors['billing_mobile'],
            ),
          ],
          if (_usesPos)
            PickerField<IndianState>(
              label: 'Place of supply',
              required: true,
              value: stateById(stateList, _v.placeOfSupplyStateId),
              display: (s) => '${s.name} (${s.code})',
              pick: (c) => pickState(c, ref),
              onChanged: (s) => setState(() {
                _v.placeOfSupplyStateId = s?.id;
                _v.placeOfSupplyName = s?.name;
                _dirty = true;
              }),
              serverError: _errors['place_of_supply_state_id'],
              helper: inter ? 'Inter-state: IGST applies' : 'Intra-state: CGST + SGST apply',
            ),
          if (t == VoucherType.purchase) ...[
            AppTextField(
              controller: _billNo,
              label: 'Supplier bill no.',
              required: true,
              serverError: _errors['reference_no'],
            ),
            DateField(
              label: 'Supplier bill date',
              required: true,
              value: _v.billDate,
              onChanged: (d) => setState(() => _v.billDate = d),
              serverError: _errors['reference_date'],
            ),
          ],
          if (_isNote) ..._noteFields(),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('More details'),
            children: [
              Builder(
                builder: (c) {
                  final ledgers =
                      ref.watch(_usesPos ? salesLedgersProvider : purchaseLedgersProvider).value ?? const <Ledger>[];
                  return AppDropdown<int>(
                    label: _usesPos ? 'Sales ledger' : 'Purchase ledger',
                    value: _v.accountLedgerId,
                    items: [
                      for (final l in ledgers) l.id,
                      if (_v.accountLedgerId != null && !ledgers.any((l) => l.id == _v.accountLedgerId))
                        _v.accountLedgerId!,
                    ],
                    itemLabel: (id) => ledgers.where((l) => l.id == id).firstOrNull?.name ?? _v.accountLedgerName ?? '',
                    onChanged: (id) => setState(() => _v.accountLedgerId = id),
                    serverError: _errors['main_ledger_id'],
                    helper: ledgerBalanceHelper(ref, _v.accountLedgerId),
                  );
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Reverse charge'),
                value: _v.reverseCharge,
                onChanged: (v) => setState(() => _v.reverseCharge = v),
              ),
              if (_v.reverseCharge)
                const Text('Tax is shown but not added to the amount payable (RCM).', style: TextStyle(fontSize: 12)),
              if (t == VoucherType.sales) ...[
                NumberField(controller: _creditDays, label: 'Credit days (payment terms)', places: 0),
                Builder(
                  builder: (c) {
                    final templates = ref.watch(invoiceTemplatesProvider).value ?? kDefaultInvoiceTemplates;
                    const useDefault = '_default';
                    return AppDropdown<String>(
                      label: 'Invoice design',
                      value: _v.template ?? useDefault,
                      items: [useDefault, for (final x in templates) x.key],
                      itemLabel: (k) => k == useDefault
                          ? 'Company default'
                          : templates.where((x) => x.key == k).firstOrNull?.name ?? k,
                      onChanged: (k) => setState(() => _v.template = k == useDefault ? null : k),
                    );
                  },
                ),
              ],
              AppTextField(controller: _narration, label: 'Narration', maxLines: 2),
            ],
          ),
          SectionHeader(
            _isNote && _v.financialNote ? 'Lines' : 'Items',
            trailing: TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add'),
              onPressed: () => _editLine(stateList, settings),
            ),
          ),
          if (_errors['items'] != null)
            Text(_errors['items']!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (_v.items.isEmpty)
            OutlinedButton.icon(
              onPressed: () => _editLine(stateList, settings),
              icon: const Icon(Icons.add_shopping_cart),
              label: Text(_isNote && _v.financialNote ? 'Add line' : 'Add item'),
            ),
          for (var i = 0; i < _v.items.length; i++) _lineCard(i, inter, stateList, settings),
          if (_v.items.isNotEmpty) _taxSummary(inter, settings),
        ],
      ),
    );
  }

  List<Widget> _noteFields() {
    final reasons = t == VoucherType.creditNote ? kCreditNoteReasons : kDebitNoteReasons;
    return [
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('GST (items)')),
          ButtonSegment(value: true, label: Text('Financial')),
        ],
        selected: {_v.financialNote},
        onSelectionChanged: (s) {
          if (_v.items.isNotEmpty && s.first != _v.financialNote) {
            showSnack(context, 'Remove the lines first to change the note type', error: true);
            return;
          }
          setState(() => _v.financialNote = s.first);
        },
      ),
      AppDropdown<String>(
        label: 'Reason',
        required: true,
        value: _v.reason,
        items: reasons,
        itemLabel: (r) => r,
        onChanged: (r) => setState(() => _v.reason = r),
        serverError: _errors['reason'],
      ),
      Row(
        children: [
          Expanded(
            child: AppTextField(
              controller: _origNo,
              label: t == VoucherType.creditNote ? 'Original invoice no.' : 'Original bill no.',
              readOnly: _v.originalVoucherId != null,
              serverError: _errors['original_number'],
            ),
          ),
          IconButton(tooltip: 'Pick from list', icon: const Icon(Icons.search), onPressed: _pickOriginal),
          if (_v.originalVoucherId != null)
            IconButton(
              tooltip: 'Unlink',
              icon: const Icon(Icons.link_off),
              onPressed: () => setState(() {
                _v.originalVoucherId = null;
                _v.isInterState = null;
              }),
            ),
        ],
      ),
      DateField(
        label: 'Original date',
        value: _v.originalDate,
        clearable: _v.originalVoucherId == null,
        onChanged: (d) => setState(() => _v.originalDate = d),
      ),
    ];
  }

  Widget _lineCard(int i, bool inter, List<IndianState> states, CompanySettings settings) {
    final item = _v.items[i];
    final r = const GstCalculator().line(
      GstLineInput(qty: item.qty, rate: item.rate, discountPct: item.discountPct, gstRate: item.gstRate),
      interState: inter,
    );
    final financial = _isNote && _v.financialNote;
    return Dismissible(
      key: ObjectKey(item),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: Theme.of(context).colorScheme.errorContainer,
        child: const Icon(Icons.delete),
      ),
      onDismissed: (_) => setState(() {
        _v.items.removeAt(i);
        _dirty = true;
      }),
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          onTap: () => _editLine(states, settings, i),
          title: Text(item.productName),
          subtitle: Text(
            [
              if (item.description != null && item.description!.trim().isNotEmpty) item.description!.trim(),
              financial
                  ? 'GST ${formatPct(item.gstRate)}'
                  : '${formatQty(item.qty)} ${item.unitCode ?? ''} × ${formatInr(item.rate)}'
                        '${item.discountPct > Decimal.zero ? ' − ${formatPct(item.discountPct)}' : ''}'
                        ' · GST ${formatPct(item.gstRate)}',
            ].join('\n'),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatInr(r.total), style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('Tax ${formatInr(r.tax)}', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }

  GstInvoiceResult _calc(bool inter, CompanySettings settings) => const GstCalculator().invoice(
    [for (final i in _v.items) GstLineInput(qty: i.qty, rate: i.rate, discountPct: i.discountPct, gstRate: i.gstRate)],
    interState: inter,
    roundOff: settings.roundOff,
  );

  Widget _taxSummary(bool inter, CompanySettings settings) {
    final r = _calc(inter, settings);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            _row('Total qty', formatQty(r.totalQty)),
            _row('Taxable', formatInr(r.taxable)),
            if (inter)
              _row('IGST', formatInr(r.igst))
            else ...[
              _row('CGST', formatInr(r.cgst)),
              _row('SGST', formatInr(r.sgst)),
            ],
            if (r.roundOff != Decimal.zero) _row('Round off', formatInr(r.roundOff)),
            const Divider(),
            _row('Grand total', formatInr(r.grandTotal), bold: true),
            if (r.rateSummary.length > 1) ...[
              const Divider(),
              for (final s in r.rateSummary)
                _row('GST ${formatPct(s.rate)} on ${formatInr(s.taxable)}', formatInr(s.totalTax), small: true),
            ],
            const SizedBox(height: 4),
            Text(
              'Preview. Final amounts are calculated by the server on save.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String a, String b, {bool bold = false, bool small = false}) {
    final style = bold
        ? Theme.of(context).textTheme.titleMedium
        : small
        ? Theme.of(context).textTheme.bodySmall
        : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(a, style: style)),
          Text(b, style: style),
        ],
      ),
    );
  }

  Widget _totalsBar(List<IndianState> states, CompanySettings settings) {
    final r = _calc(_interState(states), settings);
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainer,
          border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_v.items.length} line${_v.items.length == 1 ? '' : 's'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(formatInr(r.grandTotal), style: Theme.of(context).textTheme.titleLarge),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check),
              label: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
