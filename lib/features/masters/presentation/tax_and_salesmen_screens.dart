import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/access.dart';
import '../../../app/theme.dart';
import '../../../core/data/crud_repository.dart';
import '../../../core/lookups/lookups.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';
import '../data/master_repositories.dart';
import '../data/models.dart';

/// Masters → Salesmen (APP-MST-07, web T-239).
class SalesmenScreen extends ConsumerWidget {
  const SalesmenScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [Salesman? s]) async {
    final saved = await _openForm(
      context,
      _MasterForm(
        title: s == null ? 'New salesman' : 'Edit salesman',
        repo: ref.read(salesmanRepositoryProvider),
        id: s?.id,
        isActive: s?.isActive ?? true,
        inactiveHint: 'Off: not offered on new bills',
        fields: [
          _Field('name', 'Name', s?.name ?? '', required: true),
          _Field('mobile', 'Mobile', s?.mobile ?? '', keyboard: TextInputType.phone),
        ],
      ),
    );
    if (saved == true) ref.invalidate(salesmenProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => _MasterList<Salesman>(
    title: 'Salesmen',
    countLabel: 'salesmen',
    empty: 'No salesmen yet. Add one to choose it on sales bills and see the salesman-wise report.',
    value: ref.watch(salesmenProvider),
    onRetry: () => ref.invalidate(salesmenProvider),
    onAdd: () => _edit(context, ref),
    row: (s) => (icon: Icons.badge_outlined, title: s.name, subtitle: s.mobile, active: s.isActive),
    onTap: (s) => _edit(context, ref, s),
  );
}

/// Masters → GST tax masters (APP-MST-08, web T-246): the GST rates offered on products and bills.
class GstTaxMastersScreen extends ConsumerWidget {
  const GstTaxMastersScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [GstTaxRate? r]) async {
    final saved = await _openForm(
      context,
      _MasterForm(
        title: r == null ? 'New GST rate' : 'Edit GST rate',
        repo: ref.read(gstRateRepositoryProvider),
        id: r?.id,
        isActive: r?.isActive ?? true,
        inactiveHint: 'Off: not offered on new products and bills',
        fields: [
          _Field('rate', 'GST %', r == null ? '' : formatQty(r.rate), required: true, decimal: true),
          _Field('name', 'Description', r?.name ?? ''),
        ],
      ),
    );
    if (saved != true) return;
    ref
      ..invalidate(gstTaxRatesProvider)
      ..invalidate(gstRatesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => _MasterList<GstTaxRate>(
    title: 'GST tax masters',
    countLabel: 'GST rates',
    empty: 'No GST rates yet',
    value: ref.watch(gstTaxRatesProvider),
    onRetry: () => ref.invalidate(gstTaxRatesProvider),
    onAdd: () => _edit(context, ref),
    row: (r) => (icon: Icons.percent, title: 'GST ${formatPct(r.rate)}', subtitle: r.name, active: r.isActive),
    onTap: (r) => _edit(context, ref, r),
  );
}

Future<bool?> _openForm(BuildContext context, Widget form) =>
    showModalBottomSheet<bool>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => form);

class _MasterList<T> extends ConsumerWidget {
  const _MasterList({
    required this.title,
    required this.countLabel,
    required this.empty,
    required this.value,
    required this.onRetry,
    required this.onAdd,
    required this.row,
    required this.onTap,
  });
  final String title;
  final String countLabel;
  final String empty;
  final AsyncValue<List<T>> value;
  final VoidCallback onRetry;
  final VoidCallback onAdd;
  final ({IconData icon, String title, String? subtitle, bool active}) Function(T) row;
  final ValueChanged<T> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: CompanyAppBar(title: title),
    bottomNavigationBar: value.value == null ? null : TotalsBar(count: value.value!.length, countLabel: countLabel),
    floatingActionButton: !ref.watch(accessProvider).can('other_masters.create')
        ? null
        : FloatingActionButton(onPressed: onAdd, child: const Icon(Icons.add)),
    body: AsyncView<List<T>>(
      value: value,
      onRetry: onRetry,
      builder: (list) => list.isEmpty
          ? EmptyView(message: empty)
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                CardSection(
                  title,
                  count: list.length,
                  children: [
                    for (final item in list)
                      if (row(item) case final r)
                        NavRow(
                          icon: r.icon,
                          color: r.active ? Accents.green : AristoColors.muted,
                          title: r.title,
                          subtitle: [?r.subtitle, if (!r.active) 'Not in use'].join(' · '),
                          onTap: ref.watch(accessProvider).can('other_masters.edit') ? () => onTap(item) : null,
                        ),
                  ],
                ),
              ],
            ),
    ),
  );
}

class _Field {
  const _Field(this.key, this.label, this.value, {this.required = false, this.decimal = false, this.keyboard});
  final String key;
  final String label;
  final String value;
  final bool required;
  final bool decimal;
  final TextInputType? keyboard;
}

/// Small create / edit / delete form of a master with an "active" switch.
class _MasterForm extends StatefulWidget {
  const _MasterForm({
    required this.title,
    required this.repo,
    required this.fields,
    required this.isActive,
    required this.inactiveHint,
    this.id,
  });
  final String title;
  final CrudRepository<Object?> repo;
  final int? id;
  final List<_Field> fields;
  final bool isActive;
  final String inactiveHint;

  @override
  State<_MasterForm> createState() => _MasterFormState();
}

class _MasterFormState extends State<_MasterForm> {
  final _form = GlobalKey<FormState>();
  final _errors = ServerErrors();
  late final _c = {for (final f in widget.fields) f.key: TextEditingController(text: f.value)};
  late bool _active = widget.isActive;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    _errors.clear();
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showSnack(context, _errors.apply(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final body = <String, dynamic>{
      for (final e in _c.entries) e.key: e.value.text.trim().isEmpty ? null : e.value.text.trim(),
      'is_active': _active,
    };
    await _run(() => widget.id == null ? widget.repo.create(body) : widget.repo.update(widget.id!, body));
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(
      context,
      title: 'Delete?',
      message: 'One that is used can\'t be deleted; switch it off instead.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (ok) await _run(() => widget.repo.delete(widget.id!));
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
          Row(
            children: [
              Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.titleMedium)),
              if (widget.id != null)
                IfAllowed(
                  'other_masters.delete',
                  child: IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _busy ? null : _delete,
                  ),
                ),
            ],
          ),
          for (final f in widget.fields)
            f.decimal
                ? NumberField(
                    controller: _c[f.key]!,
                    label: f.label,
                    required: f.required,
                    validator: (v) => (decOrNull(v) ?? d100) > d100 ? 'Max 100%' : null,
                    serverError: _errors[f.key],
                  )
                : AppTextField(
                    controller: _c[f.key]!,
                    label: f.label,
                    required: f.required,
                    keyboardType: f.keyboard,
                    serverError: _errors[f.key],
                  ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('In use'),
            subtitle: Text(widget.inactiveHint),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _busy ? null : _save, child: const Text('Save')),
        ],
      ),
    ),
  );
}
