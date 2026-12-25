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
import 'source_picker.dart';
import 'voucher_number_field.dart';

/// Sales, purchase, credit note and debit note entry (APP-SAL-02/03, PUR-02/03, CDN-01/02), and the challans,
/// proforma, GST expense and fixed asset (APP-NDC-01/03).
class ItemVoucherForm extends ConsumerStatefulWidget {
  const ItemVoucherForm({super.key, required this.type, this.id, this.prefill, this.partyId, this.note});
  final VoucherType type;
  final int? id;

  /// `item` or `financial`: the kind of note chosen in the menu, so the form does not ask again.
  final String? note;

  /// Unsaved payload from "Duplicate".
  final Voucher? prefill;
  final int? partyId;

  @override
  ConsumerState<ItemVoucherForm> createState() => _ItemVoucherFormState();
}

class _ItemVoucherFormState extends ConsumerState<ItemVoucherForm> {
  final _form = GlobalKey<FormState>();
  final _errors = ServerErrors();
  final _number = TextEditingController();
  final _narration = TextEditingController();
  final _billNo = TextEditingController();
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
  bool get _usesPos => t.isSalesSide;

  /// Lines of a ledger and an amount: notes without stock, GST expense, fixed asset.
  bool get _ledgerLines => _v.usesLedgerLines;
  bool get _supplierBill => t == VoucherType.purchase || t == VoucherType.purchaseChallan || t.hasLedgerLines;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _load();
    } else if (widget.prefill != null) {
      _apply(widget.prefill!);
      if (_v.accountLedgerId == null) _defaultLedger();
    } else {
      _initNew();
    }
  }

  @override
  void dispose() {
    for (final c in [_number, _narration, _billNo, _creditDays, _origNo]) {
      c.dispose();
    }
    super.dispose();
  }

  void _apply(Voucher v) {
    _v = v;
    _number.text = v.number ?? '';
    _narration.text = v.narration ?? '';
    _billNo.text = v.billNo ?? '';
    _creditDays.text = v.creditDays?.toString() ?? '';
    _origNo.text = v.originalNumber ?? '';
  }

  Future<void> _initNew() async {
    _v.financialNote = widget.note == 'financial';
    // Null = the company's default design (Settings → Invoice design), applied by the server.
    _v.template = null;
    final fy = ref.read(companyScopeProvider).fy;
    if (!fy.contains(_v.date)) _v.date = fy.endDate.isBefore(DateTime.now()) ? fy.endDate : fy.startDate;
    await _defaultLedger();
    if (widget.partyId != null) {
      try {
        final repo = ref.read(t.isCustomerSide ? clientRepositoryProvider : supplierRepositoryProvider);
        await _setParty(await repo.get(widget.partyId!));
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  /// The company's default sales / purchase ledger.
  Future<void> _defaultLedger() async {
    if (t.isMemo || t.hasLedgerLines) return;
    try {
      final settings = await ref.read(companySettingsProvider.future);
      final list = await ref.read((_usesPos ? salesLedgersProvider : purchaseLedgersProvider).future);
      final wanted = _usesPos ? settings.defaultSalesLedgerId : settings.defaultPurchaseLedgerId;
      final pick = list.where((l) => l.id == wanted).firstOrNull ?? list.firstOrNull;
      if (pick != null) {
        _v.accountLedgerId = pick.id;
        _v.accountLedgerName = pick.name;
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  /// Adds the lines of open challans / proformas of the party to this new bill (APP-NDC-02).
  Future<void> _addSources() async {
    if (_v.partyLedgerId == null) {
      showSnack(context, 'Select the ${t.isCustomerSide ? 'client' : 'supplier'} first', error: true);
      return;
    }
    final repo = ref.read(voucherRepositoryProvider);
    final open = await runWithProgress(context, () => repo.openSources(t, _v.partyLedgerId!));
    if (open == null || !mounted) return;
    final taken = {for (final s in _v.sources) s.id};
    final left = open.where((v) => !taken.contains(v.id)).toList();
    if (left.isEmpty) {
      showSnack(context, 'No open ${t == VoucherType.sales ? 'challan or proforma' : 'challan'} of ${_v.partyName}');
      return;
    }
    final picked = await showSourcePicker(context, left);
    if (picked == null || picked.isEmpty || !mounted) return;
    final bill = await runWithProgress(context, () => repo.billFrom(picked, t));
    if (bill == null || !mounted) return;
    setState(() {
      _v.sources = [..._v.sources, ...picked];
      _v.items = [..._v.items, ...bill.items];
      _v.salesmanId ??= bill.salesmanId;
      _v.salesmanName ??= bill.salesmanName;
      _dirty = true;
    });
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
    if (l.id != _v.partyLedgerId && _v.sources.isNotEmpty) {
      // Challans belong to the earlier party.
      _v.sources = [];
      _v.items = [];
    }
    _v.partyLedgerId = l.id;
    _v.partyName = l.name;
    _v.partyGstin = l.gstin;
    _v.partyStateCode = l.stateCode;
    _v.partyMobile = l.mobile;
    if (_usesPos || t.hasLedgerLines) {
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
    final other = _usesPos || t.hasLedgerLines ? stateById(states, _v.placeOfSupplyStateId)?.code : _v.partyStateCode;
    return GstCalculator.isInterState(_companyStateCode, other);
  }

  String? _stockCheck(VoucherItem item, CompanySettings settings, {VoucherItem? replacing}) {
    if (!t.reducesStock || item.isService || item.availableStock == null || settings.allowNegativeStock) return null;
    if (_ledgerLines || item.productId == null) return null;
    final others = _v.items
        .where((i) => !identical(i, replacing) && i.productId == item.productId)
        .fold(Decimal.zero, (a, i) => a + i.qty);
    final need = others + item.qty;
    if (need > item.availableStock!) {
      return 'Only ${formatQty(item.availableStock)} ${item.unitCode ?? ''} in stock. '
          'Negative stock is turned off for this company (Tools → GST & stock settings).';
    }
    return null;
  }

  Future<void> _editLine(List<IndianState> states, CompanySettings settings, {int? index, bool charge = false}) async {
    final current = index == null ? null : _v.items[index];
    final result = await showLineEditor(
      context,
      type: t,
      interState: _interState(states),
      financial: _ledgerLines || charge || (current?.isLedgerLine ?? false),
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
        // Charges of a purchase bill are not returned with the goods.
        _v.items = [
          for (final i in full.items)
            if (i.productId != null) i.copy(),
        ];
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
    _v.typedNumber = _number.text;
    _v.narration = _narration.text.trim();
    _v.billNo = _billNo.text.trim();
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
    final title = '${_isEdit ? 'Edit' : 'New'} ${t.inText}${_isEdit && _v.number != null ? ' ${_v.number}' : ''}';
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
    final cashBanks = t.hasLedgerLines
        ? ref.watch(cashBankLedgersProvider).value ?? const <Ledger>[]
        : const <Ledger>[];
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          VoucherNumberField(
            controller: _number,
            type: t,
            isEdit: _isEdit,
            original: _v.number,
            serverError: _errors['voucher_number'],
            onChanged: (_) => setState(() => _dirty = true),
          ),
          DateField(
            label: switch (t) {
              VoucherType.sales => 'Invoice date',
              VoucherType.purchase => 'Entry date',
              _ => 'Date',
            },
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
            label: customer ? 'Client' : 'Supplier',
            // Every sales bill needs a client (Akash 22 Dec); there is no cash sale without one any more.
            // An expense or asset can also be paid on the spot, without a supplier.
            required: !t.hasLedgerLines || _v.cashBankLedgerId == null,
            requiredMessage: switch (t) {
              VoucherType.sales => customerRequiredMessage,
              VoucherType.gstExpense ||
              VoucherType.assetPurchase => 'Choose a supplier, or the cash / bank it was paid from.',
              _ => null,
            },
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
          if (t.hasLedgerLines)
            AppDropdown<int>(
              label: 'Paid from (cash / bank)',
              value: _v.cashBankLedgerId ?? 0,
              items: [
                0,
                for (final l in cashBanks) l.id,
                if (_v.cashBankLedgerId != null && !cashBanks.any((l) => l.id == _v.cashBankLedgerId))
                  _v.cashBankLedgerId!,
              ],
              itemLabel: (id) => id == 0
                  ? 'Not paid yet'
                  : cashBanks.where((l) => l.id == id).firstOrNull?.name ?? _v.cashBankLedgerName ?? '',
              onChanged: (id) => setState(() {
                _v.cashBankLedgerId = id == 0 ? null : id;
                _dirty = true;
              }),
              serverError: _errors['cash_bank_ledger_id'],
              helper: _v.cashBankLedgerId == null ? 'Leave it to pay the supplier later' : null,
            ),
          if (_usesPos || t.hasLedgerLines)
            PickerField<IndianState>(
              label: _usesPos ? 'Place of supply' : 'Supplier state',
              required: _usesPos,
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
          if (_supplierBill) ...[
            AppTextField(
              controller: _billNo,
              label: t == VoucherType.purchaseChallan ? 'Supplier challan no.' : 'Supplier bill no.',
              required: t == VoucherType.purchase,
              serverError: _errors['reference_no'],
            ),
            DateField(
              label: t == VoucherType.purchaseChallan ? 'Supplier challan date' : 'Supplier bill date',
              required: t == VoucherType.purchase,
              value: _v.billDate,
              onChanged: (d) => setState(() => _v.billDate = d),
              serverError: _errors['reference_date'],
            ),
          ],
          if (t.hasLedgerLines)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Claim input tax credit'),
              subtitle: const Text('Off: the GST is added to the cost'),
              value: _v.itcEligible,
              onChanged: (v) => setState(() {
                _v.itcEligible = v;
                _dirty = true;
              }),
            ),
          if (_isNote) ..._noteFields(),
          if (_usesPos && t != VoucherType.creditNote) _salesmanField(),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('More details'),
            children: [
              if (!t.isMemo && !t.hasLedgerLines)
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
                      itemLabel: (id) =>
                          ledgers.where((l) => l.id == id).firstOrNull?.name ?? _v.accountLedgerName ?? '',
                      onChanged: (id) => setState(() => _v.accountLedgerId = id),
                      serverError: _errors['main_ledger_id'],
                      helper: ledgerBalanceHelper(ref, _v.accountLedgerId),
                    );
                  },
                ),
              if (!t.isMemo && !t.hasLedgerLines)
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
          if (t.sources.isNotEmpty && (!_isEdit || _v.sources.isNotEmpty)) _sourcesRow(),
          SectionHeader(
            _ledgerLines ? 'Lines' : 'Items',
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
              label: Text(_ledgerLines ? 'Add line' : 'Add item'),
            ),
          for (var i = 0; i < _v.items.length; i++) _lineCard(i, inter, stateList, settings),
          if (t == VoucherType.purchase)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add charge (loading, freight, packing)'),
                onPressed: () => _editLine(stateList, settings, charge: true),
              ),
            ),
          if (_v.items.isNotEmpty) _taxSummary(inter, settings),
        ],
      ),
    );
  }

  Widget _salesmanField() {
    final all = ref.watch(salesmenProvider).value ?? const <Salesman>[];
    final shown = all.where((s) => s.isActive || s.id == _v.salesmanId).toList();
    // Businesses without salesmen don't see the field.
    if (shown.isEmpty && _v.salesmanId == null) return const SizedBox.shrink();
    return AppDropdown<int>(
      label: 'Salesman',
      value: _v.salesmanId ?? 0,
      items: [
        0,
        for (final s in shown) s.id,
        if (_v.salesmanId != null && !shown.any((s) => s.id == _v.salesmanId)) _v.salesmanId!,
      ],
      itemLabel: (id) => id == 0 ? 'None' : shown.where((s) => s.id == id).firstOrNull?.name ?? _v.salesmanName ?? '',
      onChanged: (id) => setState(() {
        _v.salesmanId = id == 0 ? null : id;
        _dirty = true;
      }),
      serverError: _errors['salesman_id'],
    );
  }

  /// Challans and proformas this bill is made from.
  Widget _sourcesRow() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_v.sources.isNotEmpty)
          Text(
            'Made from ${_v.sources.map((s) => s.number).join(', ')}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        if (!_isEdit)
          TextButton.icon(
            icon: const Icon(Icons.playlist_add),
            label: Text(t == VoucherType.sales ? 'Add from challan or proforma' : 'Add from purchase challan'),
            onPressed: _addSources,
          ),
        if (_errors['source_voucher_ids'] != null)
          Text(_errors['source_voucher_ids']!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ],
    ),
  );

  List<Widget> _noteFields() {
    final reasons = t == VoucherType.creditNote ? kCreditNoteReasons : kDebitNoteReasons;
    return [
      if (widget.note == null)
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('With stock')),
            ButtonSegment(value: true, label: Text('Without stock')),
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
    final financial = _ledgerLines || item.isLedgerLine;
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
          onTap: () => _editLine(states, settings, index: i),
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
