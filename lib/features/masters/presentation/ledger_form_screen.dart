import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/crud_repository.dart';
import '../../../core/lookups/gstin_lookup.dart';
import '../../../core/lookups/lookups.dart';
import '../../../core/money/money.dart';
import '../../../core/validators/validators.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/search_picker.dart';
import '../../../core/widgets/states.dart';
import '../data/master_repositories.dart';
import '../data/models.dart';
import 'pickers.dart';

enum LedgerMode {
  ledger('Ledger', 'ledgers'),
  client('Client', 'clients'),
  supplier('Supplier', 'suppliers');

  const LedgerMode(this.label, this.resource);
  final String label;
  final String resource;
}

CrudRepository<Ledger> ledgerRepoFor(WidgetRef ref, LedgerMode mode) => switch (mode) {
  LedgerMode.ledger => ref.read(ledgerRepositoryProvider),
  LedgerMode.client => ref.read(clientRepositoryProvider),
  LedgerMode.supplier => ref.read(supplierRepositoryProvider),
};

/// One form for ledgers, clients and suppliers (APP-LED-02, APP-CLI-02, APP-SUP-02).
/// Returns the saved [Ledger] via `context.pop`.
class LedgerFormScreen extends ConsumerStatefulWidget {
  const LedgerFormScreen({super.key, required this.mode, this.id});
  final LedgerMode mode;
  final int? id;

  @override
  ConsumerState<LedgerFormScreen> createState() => _LedgerFormScreenState();
}

class _LedgerFormScreenState extends ConsumerState<LedgerFormScreen> {
  final _form = GlobalKey<FormState>();
  final _c = {
    for (final k in [
      'name',
      'code',
      'address',
      'city',
      'gstin',
      'pan',
      'mobile',
      'email',
      'pincode',
      'opening_balance',
      'credit_limit',
      'credit_days',
      'bank_name',
      'account_no',
      'ifsc',
    ])
      k: TextEditingController(),
  };
  final _errors = ServerErrors();
  AccountGroup? _group;
  int? _pendingGroupId;
  IndianState? _state;
  bool _openingDebit = true;
  bool _gstApplicable = false;
  bool _billByBill = true;
  bool _active = true;
  bool _loading = false;
  bool _saving = false;
  bool _advanced = false;
  Object? _loadError;

  bool get _isParty => widget.mode != LedgerMode.ledger;
  bool get _isEdit => widget.id != null;

  @override
  void initState() {
    super.initState();
    _openingDebit = widget.mode != LedgerMode.supplier;
    if (_isEdit) _load();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final l = await ledgerRepoFor(ref, widget.mode).get(widget.id!);
      _c['name']!.text = l.name;
      _c['address']!.text = l.address ?? '';
      _c['city']!.text = l.city ?? '';
      _c['code']!.text = l.code ?? '';
      _c['gstin']!.text = l.gstin ?? '';
      _c['pan']!.text = l.pan ?? '';
      _c['mobile']!.text = l.mobile ?? '';
      _c['email']!.text = l.email ?? '';
      _c['pincode']!.text = l.pincode ?? '';
      _c['opening_balance']!.text = l.opening == null || l.opening!.amount == d0 ? '' : toApi(l.opening!.amount);
      _openingDebit = l.opening?.isDebit ?? _openingDebit;
      _c['credit_limit']!.text = l.creditLimit == null ? '' : toApi(l.creditLimit!);
      _c['credit_days']!.text = l.creditDays?.toString() ?? '';
      _c['bank_name']!.text = l.bankName ?? '';
      _c['account_no']!.text = l.accountNo ?? '';
      _c['ifsc']!.text = l.ifsc ?? '';
      _gstApplicable = l.gstApplicable;
      _billByBill = l.billByBill;
      _active = l.isActive;
      _pendingGroupId = l.groupId;
      if (l.stateId != null) {
        final states = await ref.read(statesProvider.future);
        _state = stateById(states, l.stateId);
      }
      if (_pendingGroupId != null && !_isParty) {
        final tree = await ref.read(groupTreeProvider.future);
        _group = AccountGroup.flatten(tree).map((e) => e.$1).where((g) => g.id == _pendingGroupId).firstOrNull;
      }
    } catch (e) {
      _loadError = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  /// Which sections to show for a plain ledger, based on its group.
  bool get _showParty {
    if (_isParty) return true;
    final n = _group?.name.toLowerCase() ?? '';
    return n.contains('debtor') || n.contains('creditor') || _gstApplicable;
  }

  bool get _showBank {
    final n = _group?.name.toLowerCase() ?? '';
    return !_isParty && (n.contains('bank') || n.contains('loan') || n.contains('od'));
  }

  Future<void> _onGstin(String v) async {
    final g = v.trim().toUpperCase();
    if (g.length >= 12 && _c['pan']!.text.isEmpty) _c['pan']!.text = Validators.panFromGstin(g)!;
    if (g.length >= 2) {
      final states = await ref.read(statesProvider.future);
      final s = stateByCode(states, g.substring(0, 2));
      if (s != null && _state?.id != s.id && mounted) setState(() => _state = s);
    }
  }

  Future<void> _onFetched(GstinDetails d) async {
    d.fillInto(
      nameField: _c['name']!,
      addressField: _c['address']!,
      cityField: _c['city']!,
      pincodeField: _c['pincode']!,
      panField: _c['pan']!,
    );
    final states = await ref.read(statesProvider.future);
    if (mounted) setState(() => _state = stateById(states, d.stateId) ?? _state);
  }

  Future<void> _save() async {
    _errors.clear();
    if (!_form.currentState!.validate()) {
      setState(() {});
      return;
    }
    setState(() => _saving = true);
    String t(String k) => _c[k]!.text.trim();
    final body = <String, dynamic>{
      'name': t('name'),
      if (!_isParty) 'group_id': _group?.id,
      'opening_balance': toApi(dec(t('opening_balance'))),
      'opening_type': _openingDebit ? 'dr' : 'cr',
      'address': t('address'),
      'state_id': _state?.id,
      'gstin': t('gstin').toUpperCase(),
      'pan': t('pan').toUpperCase(),
      'mobile': t('mobile'),
      'email': t('email'),
      'pincode': t('pincode'),
      'credit_limit': t('credit_limit').isEmpty ? null : toApi(dec(t('credit_limit'))),
      'credit_days': int.tryParse(t('credit_days')),
      'city': t('city'),
      'code': t('code'),
      if (!_isParty) ...{
        'gst_applicable': _gstApplicable,
        'maintain_bill_by_bill': _billByBill,
        'is_active': _active,
        'bank_name': t('bank_name'),
        'bank_account_no': t('account_no'),
        'ifsc': t('ifsc').toUpperCase(),
      },
    };
    body.removeWhere((_, v) => v == null);
    try {
      final repo = ledgerRepoFor(ref, widget.mode);
      final saved = _isEdit ? await repo.update(widget.id!, body) : await repo.create(body);
      ref.invalidate(cashBankLedgersProvider);
      ref.invalidate(bankLedgersProvider);
      if (mounted) {
        showSnack(context, '${widget.mode.label} saved');
        context.pop(saved);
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
    final title = '${_isEdit ? 'Edit' : 'New'} ${widget.mode.label.toLowerCase()}';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: _loading
          ? const LoadingView()
          : _loadError != null
          ? ErrorView(error: _loadError!, onRetry: _load)
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  AppTextField(
                    controller: _c['name']!,
                    label: _isParty ? 'Firm name' : 'Ledger name',
                    required: true,
                    capitalizeWords: true,
                    serverError: _errors['name'],
                  ),
                  AppTextField(controller: _c['code']!, label: 'Code (optional)', serverError: _errors['code']),
                  if (!_isParty)
                    PickerField<AccountGroup>(
                      label: 'Under group',
                      required: true,
                      value: _group,
                      display: (g) => g.name,
                      pick: (c) => pickGroup(c, ref),
                      onChanged: (g) => setState(() => _group = g),
                      serverError: _errors['group_id'],
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: NumberField(
                          controller: _c['opening_balance']!,
                          label: 'Opening balance',
                          prefixText: '₹ ',
                          serverError: _errors['opening_balance'],
                        ),
                      ),
                      const SizedBox(width: 12),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, label: Text('Dr')),
                          ButtonSegment(value: false, label: Text('Cr')),
                        ],
                        selected: {_openingDebit},
                        onSelectionChanged: (s) => setState(() => _openingDebit = s.first),
                      ),
                    ],
                  ),
                  if (!_isParty)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('GST applicable'),
                      value: _gstApplicable,
                      onChanged: (v) => setState(() => _gstApplicable = v),
                    ),
                  if (_showParty) ..._partyFields(),
                  if (_showBank) ..._bankFields(),
                  if (_isParty)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Advanced'),
                      initiallyExpanded: _advanced,
                      onExpansionChanged: (v) => _advanced = v,
                      children: _creditFields(),
                    )
                  else ...[
                    if (_showParty) ..._creditFields(),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Maintain bill-by-bill'),
                      value: _billByBill,
                      onChanged: (v) => setState(() => _billByBill = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active'),
                      value: _active,
                      onChanged: (v) => setState(() => _active = v),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _saving ? null : _save, child: const Text('Save')),
                ],
              ),
            ),
    );
  }

  List<Widget> _partyFields() => [
    const SectionHeader('Contact & GST'),
    AppTextField(controller: _c['address']!, label: 'Address', maxLines: 2, serverError: _errors['address']),
    AppTextField(controller: _c['city']!, label: 'City', capitalizeWords: true, serverError: _errors['city']),
    PickerField<IndianState>(
      label: 'State',
      required: _isParty,
      value: _state,
      display: (s) => '${s.name} (${s.code})',
      pick: (c) => pickState(c, ref),
      onChanged: (s) => setState(() => _state = s),
      serverError: _errors['state_id'],
      helper: _isParty ? 'Used for place of supply (CGST+SGST or IGST)' : null,
    ),
    AppTextField(
      controller: _c['gstin']!,
      label: 'GSTIN',
      upperCase: true,
      maxLength: 15,
      hint: 'Leave empty for unregistered (B2C)',
      onChanged: _onGstin,
      suffixIcon: GstinFetchButton(gstin: _c['gstin']!, onFetched: _onFetched),
      validator: (v) => Validators.gstin(v, stateCode: _state?.code),
      serverError: _errors['gstin'],
    ),
    AppTextField(
      controller: _c['pan']!,
      label: 'PAN',
      upperCase: true,
      maxLength: 10,
      validator: Validators.pan,
      serverError: _errors['pan'],
    ),
    AppTextField(
      controller: _c['mobile']!,
      label: 'Mobile',
      keyboardType: TextInputType.phone,
      maxLength: 10,
      validator: Validators.mobile,
      serverError: _errors['mobile'],
    ),
    AppTextField(
      controller: _c['email']!,
      label: 'Email',
      keyboardType: TextInputType.emailAddress,
      validator: Validators.email,
      serverError: _errors['email'],
    ),
    AppTextField(
      controller: _c['pincode']!,
      label: 'Pincode',
      keyboardType: TextInputType.number,
      maxLength: 6,
      validator: Validators.pincode,
      serverError: _errors['pincode'],
    ),
  ];

  List<Widget> _creditFields() => [
    NumberField(
      controller: _c['credit_limit']!,
      label: 'Credit limit',
      prefixText: '₹ ',
      serverError: _errors['credit_limit'],
    ),
    NumberField(controller: _c['credit_days']!, label: 'Credit days', places: 0, serverError: _errors['credit_days']),
  ];

  List<Widget> _bankFields() => [
    const SectionHeader('Bank details'),
    AppTextField(controller: _c['bank_name']!, label: 'Bank name', capitalizeWords: true),
    AppTextField(controller: _c['account_no']!, label: 'Account number', keyboardType: TextInputType.number),
    AppTextField(
      controller: _c['ifsc']!,
      label: 'IFSC',
      upperCase: true,
      maxLength: 11,
      validator: Validators.ifsc,
      serverError: _errors['ifsc'],
    ),
  ];
}
