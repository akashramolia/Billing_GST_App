import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/context/app_context.dart';
import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/search_picker.dart';
import '../../../core/widgets/states.dart';
import '../../masters/data/master_repositories.dart';
import '../../masters/data/models.dart';
import '../../masters/presentation/pickers.dart';
import '../data/voucher.dart';
import '../data/voucher_repository.dart';
import 'voucher_number_field.dart';

/// Receipt, payment and journal entry (APP-RCP-01/02, APP-PAY-01/02, APP-JRN-01).
class LedgerVoucherForm extends ConsumerStatefulWidget {
  const LedgerVoucherForm({super.key, required this.type, this.id, this.prefill, this.partyId});
  final VoucherType type;
  final int? id;
  final Voucher? prefill;
  final int? partyId;

  @override
  ConsumerState<LedgerVoucherForm> createState() => _LedgerVoucherFormState();
}

class _LedgerVoucherFormState extends ConsumerState<LedgerVoucherForm> {
  final _form = GlobalKey<FormState>();
  final _errors = ServerErrors();
  final _number = TextEditingController();
  final _narration = TextEditingController();
  final _reference = TextEditingController();
  final _cheque = TextEditingController();
  final List<TextEditingController> _amounts = [];
  late String _clientUuid = const Uuid().v4();
  late Voucher _v = Voucher(type: widget.type, date: DateTime.now(), paymentMode: 'cash');
  bool _loading = false;
  bool _saving = false;
  bool _dirty = false;
  Object? _loadError;

  VoucherType get t => widget.type;
  bool get _journal => t == VoucherType.journal;
  bool get _isEdit => widget.id != null;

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
    for (final c in [_number, _narration, _reference, _cheque, ..._amounts]) {
      c.dispose();
    }
    super.dispose();
  }

  void _apply(Voucher v) {
    _v = v;
    _number.text = v.number ?? '';
    _narration.text = v.narration ?? '';
    _reference.text = v.referenceNo ?? '';
    _cheque.text = v.chequeNo ?? '';
    for (final c in _amounts) {
      c.dispose();
    }
    _amounts
      ..clear()
      ..addAll(v.lines.map((l) => TextEditingController(text: l.amount == Decimal.zero ? '' : toApi(l.amount))));
    if (_v.lines.isEmpty) _addLine();
  }

  void _addLine({bool? debit}) {
    final isDebit =
        debit ??
        (_journal
            ? _difference() >= Decimal.zero
                  ? false
                  : true
            : true);
    _v.lines.add(LedgerLine(isDebit: _journal ? isDebit : t == VoucherType.payment));
    final c = TextEditingController();
    if (_journal) {
      final diff = _difference().abs();
      if (diff > Decimal.zero) c.text = toApi(diff);
    }
    _amounts.add(c);
  }

  Future<void> _initNew() async {
    final fy = ref.read(companyScopeProvider).fy;
    if (!fy.contains(_v.date)) _v.date = fy.endDate.isBefore(DateTime.now()) ? fy.endDate : fy.startDate;
    if (_journal) {
      _addLine(debit: true);
      _addLine(debit: false);
    } else {
      _addLine();
      try {
        final cb = await ref.read(cashBankLedgersProvider.future);
        final cash = cb.where((l) => l.name.toLowerCase().contains('cash')).firstOrNull ?? cb.firstOrNull;
        if (cash != null) {
          _v.cashBankLedgerId = cash.id;
          _v.cashBankLedgerName = cash.name;
        }
      } catch (_) {}
      if (widget.partyId != null) {
        try {
          final l = await ref.read(ledgerRepositoryProvider).get(widget.partyId!);
          _v.lines.first
            ..ledgerId = l.id
            ..ledgerName = l.name;
        } catch (_) {}
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      _apply(await ref.read(voucherRepositoryProvider).get(t, widget.id!));
      _clientUuid = const Uuid().v4();
    } catch (e) {
      _loadError = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _syncAmounts() {
    for (var i = 0; i < _v.lines.length; i++) {
      _v.lines[i].amount = decOrNull(_amounts[i].text) ?? Decimal.zero;
    }
  }

  Decimal get _drTotal => sum(_v.lines.where((l) => l.isDebit).map((l) => l.amount));
  Decimal get _crTotal => sum(_v.lines.where((l) => !l.isDebit).map((l) => l.amount));
  Decimal _difference() {
    _syncAmounts();
    return _drTotal - _crTotal;
  }

  Decimal get _total => sum(_v.lines.map((l) => l.amount));

  bool get _balanced => _drTotal == _crTotal && _drTotal > Decimal.zero;

  Future<void> _allocate(int i) async {
    final line = _v.lines[i];
    if (line.ledgerId == null || line.amount <= Decimal.zero) {
      showSnack(context, 'Select the party and enter the amount first', error: true);
      return;
    }
    final result = await showModalBottomSheet<List<BillAllocation>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AllocationSheet(line: line),
    );
    if (result != null) setState(() => line.allocations = result);
  }

  Future<void> _save() async {
    _errors.clear();
    _syncAmounts();
    if (!_form.currentState!.validate()) {
      setState(() {});
      return;
    }
    _v.lines.removeWhere((l) => l.ledgerId == null && l.amount == Decimal.zero);
    if (_v.lines.isEmpty) {
      showSnack(context, 'Add at least one line', error: true);
      setState(_addLine);
      return;
    }
    if (_journal && !_balanced) {
      showSnack(context, 'Total debit must equal total credit', error: true);
      return;
    }
    if (_journal) {
      final dr = _v.lines.where((l) => l.isDebit).map((l) => l.ledgerId).toSet();
      final both = _v.lines.where((l) => !l.isDebit && dr.contains(l.ledgerId));
      if (both.isNotEmpty) {
        final ok = await confirmDialog(
          context,
          title: 'Same ledger on both sides',
          message: '${both.first.ledgerName} is both debited and credited. Save anyway?',
          confirmLabel: 'Save',
        );
        if (!ok || !mounted) return;
      }
    }
    if (!mounted) return;
    for (final l in _v.lines) {
      final allocated = sum(l.allocations.map((a) => a.amount));
      if (allocated > l.amount) {
        showSnack(context, 'Bill allocations for ${l.ledgerName} exceed the amount', error: true);
        return;
      }
    }
    _v
      ..narration = _narration.text.trim()
      ..referenceNo = _reference.text.trim()
      ..chequeNo = _cheque.text.trim();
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
    final fy = ref.watch(companyScopeProvider).fy;
    _syncAmounts();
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
        appBar: AppBar(
          title: Text(
            '${_isEdit ? 'Edit' : 'New'} ${t.label.toLowerCase()}${_v.number == null ? '' : ' ${_v.number}'}',
          ),
        ),
        body: _loading
            ? const LoadingView()
            : _loadError != null
            ? ErrorView(error: _loadError!, onRetry: _load)
            : Form(
                key: _form,
                onChanged: () => _dirty = true,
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
                      label: 'Date',
                      required: true,
                      value: _v.date,
                      firstDate: fy.startDate,
                      lastDate: fy.endDate,
                      onChanged: (d) => setState(() => _v.date = d ?? _v.date),
                      serverError: _errors['date'],
                    ),
                    if (!_journal) ..._cashBankHeader(),
                    SectionHeader(
                      _journal ? 'Entries' : (t == VoucherType.receipt ? 'Received from' : 'Paid to'),
                      trailing: TextButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Add line'),
                        onPressed: () => setState(_addLine),
                      ),
                    ),
                    if (_errors['items'] != null)
                      Text(_errors['items']!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    for (var i = 0; i < _v.lines.length; i++) _lineRow(i),
                    AppTextField(controller: _narration, label: 'Narration', maxLines: 2),
                  ],
                ),
              ),
        bottomNavigationBar: _loading || _loadError != null ? null : _bottomBar(),
      ),
    );
  }

  List<Widget> _cashBankHeader() {
    final cb = ref.watch(cashBankLedgersProvider).value ?? const <Ledger>[];
    return [
      AppDropdown<int>(
        label: t == VoucherType.receipt ? 'Received into (cash / bank)' : 'Paid from (cash / bank)',
        required: true,
        value: _v.cashBankLedgerId,
        items: [
          for (final l in cb) l.id,
          if (_v.cashBankLedgerId != null && !cb.any((l) => l.id == _v.cashBankLedgerId)) _v.cashBankLedgerId!,
        ],
        itemLabel: (id) => cb.where((l) => l.id == id).firstOrNull?.name ?? _v.cashBankLedgerName ?? '',
        onChanged: (id) => setState(() {
          _v.cashBankLedgerId = id;
          final name = cb.where((l) => l.id == id).firstOrNull?.name.toLowerCase() ?? '';
          if (name.contains('cash')) {
            _v.paymentMode = 'cash';
          } else if (_v.paymentMode == 'cash') {
            _v.paymentMode = 'bank';
          }
        }),
        serverError: _errors['cash_bank_ledger_id'],
        helper: ledgerBalanceHelper(ref, _v.cashBankLedgerId),
      ),
      AppDropdown<String>(
        label: 'Payment mode',
        required: true,
        value: _v.paymentMode,
        items: kPaymentModes,
        itemLabel: paymentModeLabel,
        onChanged: (m) => setState(() => _v.paymentMode = m),
        serverError: _errors['payment_mode'],
      ),
      if (_v.paymentMode != 'cash')
        AppTextField(
          controller: _reference,
          label: t == VoucherType.receipt ? 'UTR / transaction no.' : 'Reference no.',
          serverError: _errors['reference_no'],
        ),
      if (_v.paymentMode == 'cheque') ...[
        AppTextField(
          controller: _cheque,
          label: 'Cheque no.',
          keyboardType: TextInputType.number,
          serverError: _errors['cheque_no'],
        ),
        DateField(label: 'Cheque date', value: _v.chequeDate, onChanged: (d) => setState(() => _v.chequeDate = d)),
      ],
    ];
  }

  Widget _lineRow(int i) {
    final line = _v.lines[i];
    final allocated = sum(line.allocations.map((a) => a.amount));
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
        child: Column(
          children: [
            Row(
              children: [
                if (_journal)
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                    segments: const [
                      ButtonSegment(value: true, label: Text('Dr')),
                      ButtonSegment(value: false, label: Text('Cr')),
                    ],
                    selected: {line.isDebit},
                    onSelectionChanged: (s) => setState(() => line.isDebit = s.first),
                  ),
                if (_journal) const SizedBox(width: 8),
                Expanded(
                  child: PickerField<String>(
                    label: 'Ledger',
                    required: true,
                    value: line.ledgerName,
                    display: (s) => s,
                    pick: (c) async {
                      final l = await (_journal
                          ? pickLedger(c, ref)
                          : showSearchPicker<Ledger>(
                              c,
                              title: t == VoucherType.receipt ? 'Received from' : 'Paid to',
                              search: searchFromPaged(
                                ref.read(ledgerRepositoryProvider).list,
                                filters: {'exclude_cash_bank': 1},
                              ),
                              label: (l) => l.name,
                              subtitle: ledgerSubtitle,
                            ));
                      if (l == null) return null;
                      setState(() {
                        line.ledgerId = l.id;
                        line.ledgerName = l.name;
                        line.allocations = [];
                        _dirty = true;
                      });
                      return l.name;
                    },
                    onChanged: (_) {},
                    serverError: _errors['lines.$i.ledger_id'],
                    helper: ledgerBalanceHelper(ref, line.ledgerId),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: _v.lines.length <= (_journal ? 2 : 1)
                      ? null
                      : () => setState(() {
                          _v.lines.removeAt(i);
                          _amounts.removeAt(i).dispose();
                        }),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: NumberField(
                    controller: _amounts[i],
                    label: 'Amount',
                    required: true,
                    prefixText: '₹ ',
                    validator: (v) => (decOrNull(v) ?? Decimal.zero) <= Decimal.zero ? 'Enter amount' : null,
                    onChanged: (_) => setState(() {}),
                    serverError: _errors['lines.$i.amount'],
                  ),
                ),
                if (!_journal) ...[
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () => _allocate(i),
                    icon: const Icon(Icons.receipt, size: 18),
                    label: Text(
                      line.allocations.isEmpty ? 'Bill-wise' : 'Bills ${formatInr(allocated, symbol: false)}',
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar() {
    final diff = _drTotal - _crTotal;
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
              child: _journal
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Dr ${formatInr(_drTotal)}   Cr ${formatInr(_crTotal)}'),
                        Text(
                          diff == Decimal.zero
                              ? 'Balanced'
                              : 'Difference ${formatInr(diff.abs())} ${diff > Decimal.zero ? 'Dr' : 'Cr'}',
                          style: TextStyle(
                            color: diff == Decimal.zero ? Colors.green.shade700 : Theme.of(context).colorScheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  : Text(formatInr(_total), style: Theme.of(context).textTheme.titleLarge),
            ),
            FilledButton.icon(
              onPressed: _saving || (_journal && !_balanced) ? null : _save,
              icon: const Icon(Icons.check),
              label: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Allocate a receipt/payment line against pending bills; remainder becomes advance / on account.
class _AllocationSheet extends ConsumerStatefulWidget {
  const _AllocationSheet({required this.line});
  final LedgerLine line;
  @override
  ConsumerState<_AllocationSheet> createState() => _AllocationSheetState();
}

class _AllocationSheetState extends ConsumerState<_AllocationSheet> {
  List<Map<String, dynamic>>? _bills;
  Object? _error;
  final Map<int, TextEditingController> _c = {};
  String _remainderType = 'advance';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bills = await ref.read(ledgerExtrasProvider).outstandingBills(widget.line.ledgerId!);
      for (final b in bills) {
        final id = b.intOf('id', b.intOf('bill_reference_id'));
        final existing = widget.line.allocations.where((a) => a.billReferenceId == id).firstOrNull;
        _c[id] = TextEditingController(text: existing == null ? '' : toApi(existing.amount));
      }
      final rem = widget.line.allocations.where((a) => a.type != 'against').firstOrNull;
      if (rem != null) _remainderType = rem.type;
      setState(() => _bills = bills);
    } catch (e) {
      setState(() => _error = e);
    }
  }

  Decimal get _allocated => sum(_c.values.map((c) => decOrNull(c.text) ?? Decimal.zero));

  void _autoAllocate() {
    var left = widget.line.amount;
    for (final b in _bills ?? const <Map<String, dynamic>>[]) {
      final id = b.intOf('id', b.intOf('bill_reference_id'));
      final pending = (b.decOrNull('pending') ?? b.dec('pending_amount'));
      final take = left < pending ? left : pending;
      _c[id]!.text = take > Decimal.zero ? toApi(take) : '';
      left -= take;
      if (left < Decimal.zero) left = Decimal.zero;
    }
    setState(() {});
  }

  void _done() {
    final result = <BillAllocation>[];
    for (final b in _bills ?? const <Map<String, dynamic>>[]) {
      final id = b.intOf('id', b.intOf('bill_reference_id'));
      final amt = decOrNull(_c[id]!.text) ?? Decimal.zero;
      if (amt > (b.decOrNull('pending') ?? b.dec('pending_amount'))) {
        showSnack(
          context,
          'Allocation for ${b.str('bill_no', b.str('voucher_number'))} is more than pending',
          error: true,
        );
        return;
      }
      if (amt > Decimal.zero) {
        result.add(
          BillAllocation(
            type: 'against',
            billReferenceId: id,
            billNo: b.str('bill_no', b.str('voucher_number')),
            amount: amt,
          ),
        );
      }
    }
    final remainder = widget.line.amount - _allocated;
    if (remainder < Decimal.zero) {
      showSnack(context, 'Allocated more than the line amount', error: true);
      return;
    }
    if (remainder > Decimal.zero) result.add(BillAllocation(type: _remainderType, amount: remainder));
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final remainder = widget.line.amount - _allocated;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          children: [
            ListTile(
              title: Text('Bill-wise: ${widget.line.ledgerName}'),
              subtitle: Text('Amount ${formatInr(widget.line.amount)}'),
              trailing: TextButton(onPressed: _bills == null ? null : _autoAllocate, child: const Text('Auto')),
            ),
            const Divider(height: 1),
            Expanded(
              child: _error != null
                  ? ErrorView(error: _error!, onRetry: _load)
                  : _bills == null
                  ? const LoadingView()
                  : _bills!.isEmpty
                  ? const EmptyView(message: 'No pending bills. The amount will be recorded as advance / on account.')
                  : ListView(
                      children: [
                        for (final b in _bills!)
                          ListTile(
                            title: Text(b.str('bill_no', b.str('voucher_number'))),
                            subtitle: Text(
                              '${displayDate((b.dateOrNull('bill_date') ?? b.dateOrNull('date')))} · Pending ${formatInr((b.decOrNull('pending') ?? b.dec('pending_amount')))}',
                            ),
                            trailing: SizedBox(
                              width: 120,
                              child: NumberField(
                                dense: true,
                                controller: _c[b.intOf('id', b.intOf('bill_reference_id'))]!,
                                label: 'Adjust',
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(child: Text('Allocated')),
                      Text(formatInr(_allocated)),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(child: Text('Remaining ${formatInr(remainder)} as')),
                      DropdownButton<String>(
                        value: _remainderType,
                        items: const [
                          DropdownMenuItem(value: 'advance', child: Text('Advance')),
                          DropdownMenuItem(value: 'on_account', child: Text('On account')),
                        ],
                        onChanged: (v) => setState(() => _remainderType = v ?? _remainderType),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(onPressed: _done, child: const Text('Done')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
