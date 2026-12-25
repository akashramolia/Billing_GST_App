import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/context/app_context.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/search_picker.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../masters/presentation/pickers.dart';
import '../data/voucher.dart';
import '../data/voucher_repository.dart';
import 'voucher_number_field.dart';

/// Stock voucher (APP-NDC-04, web module 26): goods in or out without a bill, with a reason.
class StockVoucherForm extends ConsumerStatefulWidget {
  const StockVoucherForm({super.key, this.id, this.prefill});
  final int? id;
  final Voucher? prefill;

  @override
  ConsumerState<StockVoucherForm> createState() => _StockVoucherFormState();
}

class _StockVoucherFormState extends ConsumerState<StockVoucherForm> {
  static const _type = VoucherType.stockJournal;

  final _form = GlobalKey<FormState>();
  final _errors = ServerErrors();
  final _number = TextEditingController();
  final _reason = TextEditingController();
  final _narration = TextEditingController();
  final _clientUuid = const Uuid().v4();
  late Voucher _v = widget.prefill ?? Voucher(type: _type, date: DateTime.now());
  bool _loading = false;
  bool _saving = false;
  Object? _loadError;

  bool get _isEdit => widget.id != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _load();
      return;
    }
    final fy = ref.read(companyScopeProvider).fy;
    if (!fy.contains(_v.date)) _v.date = fy.endDate.isBefore(DateTime.now()) ? fy.endDate : fy.startDate;
    _fill();
  }

  @override
  void dispose() {
    for (final c in [_number, _reason, _narration]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill() {
    _number.text = _v.number ?? '';
    _reason.text = _v.reason ?? '';
    _narration.text = _v.narration ?? '';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      _v = await ref.read(voucherRepositoryProvider).get(_type, widget.id!);
      _fill();
    } catch (e) {
      _loadError = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _editLine([int? index]) async {
    final line = await showModalBottomSheet<VoucherItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _StockLineSheet(initial: index == null ? null : _v.items[index]),
    );
    if (line == null) return;
    setState(() => index == null ? _v.items.add(line) : _v.items[index] = line);
  }

  Future<void> _save() async {
    _errors.clear();
    if (!_form.currentState!.validate()) return;
    if (_v.items.isEmpty) {
      showSnack(context, 'Add at least one item', error: true);
      return;
    }
    _v
      ..typedNumber = _number.text
      ..reason = _reason.text.trim()
      ..narration = _narration.text.trim();
    setState(() => _saving = true);
    try {
      final repo = ref.read(voucherRepositoryProvider);
      final saved = _isEdit ? await repo.update(_v, _clientUuid) : await repo.create(_v, _clientUuid);
      if (!mounted) return;
      showSnack(context, '${_type.label} ${saved.number ?? ''} saved');
      _isEdit ? context.pop(true) : context.pushReplacement('/vouchers/${_type.key}/${saved.id}');
    } catch (e) {
      if (mounted) showSnack(context, _errors.apply(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fy = ref.watch(companyScopeProvider).fy;
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit stock voucher ${_v.number ?? ''}' : 'New stock voucher')),
      body: _loading
          ? const LoadingView()
          : _loadError != null
          ? ErrorView(error: _loadError!, onRetry: _load)
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  VoucherNumberField(
                    controller: _number,
                    type: _type,
                    isEdit: _isEdit,
                    original: _v.number,
                    serverError: _errors['voucher_number'],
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
                  AppTextField(
                    controller: _reason,
                    label: 'Reason',
                    required: true,
                    maxLength: 255,
                    serverError: _errors['reason'],
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final r in kStockReasons)
                        ActionChip(label: Text(r), onPressed: () => setState(() => _reason.text = r)),
                    ],
                  ),
                  SectionHeader(
                    'Items',
                    trailing: TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Add'),
                      onPressed: _editLine,
                    ),
                  ),
                  if (_v.items.isEmpty)
                    OutlinedButton.icon(
                      onPressed: _editLine,
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('Add item'),
                    ),
                  for (final (i, item) in _v.items.indexed)
                    OutlineCard(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        onTap: () => _editLine(i),
                        leading: Icon(
                          item.stockIn ? Icons.south_west : Icons.north_east,
                          color: item.stockIn ? Accents.green : Accents.red,
                        ),
                        title: Text(item.productName),
                        subtitle: Text(
                          [
                            '${item.stockIn ? 'Stock in' : 'Stock out'} · ${formatQty(item.qty)} ${item.unitCode ?? ''}'
                                .trim(),
                            if (item.stockIn && item.rate > Decimal.zero) formatInr(item.rate),
                          ].join(' × '),
                        ),
                        trailing: IconButton(
                          tooltip: 'Remove',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => setState(() => _v.items.removeAt(i)),
                        ),
                      ),
                    ),
                  AppTextField(controller: _narration, label: 'Narration', maxLines: 2),
                ],
              ),
            ),
      bottomNavigationBar: _loading || _loadError != null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    Expanded(child: Text(stockLinesSummary(_v.items))),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.check),
                      label: const Text('Save'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// "3 items · in 12 · out 4.5" under the form and on the voucher.
String stockLinesSummary(List<VoucherItem> items) {
  final into = sum(items.where((i) => i.stockIn).map((i) => i.qty));
  final out = sum(items.where((i) => !i.stockIn).map((i) => i.qty));
  return [
    '${items.length} ${items.length == 1 ? 'item' : 'items'}',
    if (into > Decimal.zero) 'in ${formatQty(into)}',
    if (out > Decimal.zero) 'out ${formatQty(out)}',
  ].join(' · ');
}

class _StockLineSheet extends ConsumerStatefulWidget {
  const _StockLineSheet({this.initial});
  final VoucherItem? initial;
  @override
  ConsumerState<_StockLineSheet> createState() => _StockLineSheetState();
}

class _StockLineSheetState extends ConsumerState<_StockLineSheet> {
  final _form = GlobalKey<FormState>();
  late final VoucherItem _item = widget.initial?.copy() ?? VoucherItem();
  late final _qty = TextEditingController(text: widget.initial == null ? '1' : formatQty(_item.qty));
  late final _rate = TextEditingController(text: _item.rate == Decimal.zero ? '' : formatRate(_item.rate));

  @override
  void dispose() {
    _qty.dispose();
    _rate.dispose();
    super.dispose();
  }

  void _done() {
    if (!_form.currentState!.validate()) return;
    _item.qty = decOrNull(_qty.text) ?? Decimal.zero;
    _item.rate = _item.stockIn ? decOrNull(_rate.text) ?? Decimal.zero : Decimal.zero;
    Navigator.pop(context, _item);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Form(
      key: _form,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.initial == null ? 'Add item' : 'Edit item', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Stock out')),
              ButtonSegment(value: true, label: Text('Stock in')),
            ],
            selected: {_item.stockIn},
            onSelectionChanged: (s) => setState(() => _item.stockIn = s.first),
          ),
          PickerField<String>(
            label: 'Product',
            required: true,
            value: _item.productId == null ? null : _item.productName,
            display: (s) => s,
            pick: (c) async {
              final p = await pickProduct(c, ref);
              if (p == null) return null;
              if (p.isService) {
                if (c.mounted) showSnack(c, 'A service has no stock. Choose goods.', error: true);
                return null;
              }
              _item
                ..productId = p.id
                ..productName = p.name
                ..unitCode = p.unitCode
                ..availableStock = p.currentStock;
              if (p.purchaseRate != null) _rate.text = formatRate(p.purchaseRate!);
              return p.name;
            },
            onChanged: (_) => setState(() {}),
            helper: _item.availableStock == null
                ? null
                : 'In stock: ${formatQty(_item.availableStock)} ${_item.unitCode ?? ''}',
          ),
          NumberField(
            controller: _qty,
            label: 'Qty',
            places: 3,
            required: true,
            suffixText: _item.unitCode,
            validator: (v) => (decOrNull(v) ?? Decimal.zero) > Decimal.zero ? null : 'More than zero',
          ),
          if (_item.stockIn)
            NumberField(controller: _rate, label: 'Cost rate (empty: last cost)', places: 4, prefixText: '₹ '),
          const SizedBox(height: 12),
          FilledButton(onPressed: _done, child: const Text('Done')),
        ],
      ),
    ),
  );
}
