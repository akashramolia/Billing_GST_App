import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/access.dart';
import '../../../core/lookups/lookups.dart';
import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/validators/validators.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../../app/theme.dart';
import '../../history/presentation/history_screen.dart';
import '../../company/presentation/company_screens.dart';
import '../data/master_repositories.dart';
import '../data/models.dart';
import 'statement_view.dart';

/// Product list with category and low-stock filters (APP-PRD-01).
class ProductListScreen extends ConsumerStatefulWidget {
  const ProductListScreen({super.key, this.lowStockOnly = false});
  final bool lowStockOnly;
  @override
  ConsumerState<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends ConsumerState<ProductListScreen> {
  final _controller = PagedListController();
  int? _categoryId;
  late bool _lowStock = widget.lowStockOnly;

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).value ?? const <Category>[];
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Products'),
      floatingActionButton: !ref.watch(accessProvider).canOpen('/products/new')
          ? null
          : FloatingActionButton(
              onPressed: () async {
                if (await context.push<Product>('/products/new') != null) _controller.refresh();
              },
              child: const Icon(Icons.add),
            ),
      body: PagedListView<Product>(
        controller: _controller,
        fetch: ref.read(productRepositoryProvider).list,
        countLabel: 'products',
        totalLabels: const {'stock_value': 'Stock value'},
        searchHint: 'Search name, code or HSN',
        filters: {'category_id': _categoryId, if (_lowStock) 'low_stock': 1},
        emptyMessage: 'No products yet',
        header: SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              FilterChip(
                label: const Text('Low stock'),
                selected: _lowStock,
                onSelected: (v) => setState(() => _lowStock = v),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('All categories'),
                selected: _categoryId == null,
                onSelected: (_) => setState(() => _categoryId = null),
              ),
              for (final c in categories) ...[
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(c.name),
                  selected: _categoryId == c.id,
                  onSelected: (_) => setState(() => _categoryId = c.id),
                ),
              ],
            ],
          ),
        ),
        itemBuilder: (c, p) => ListTile(
          title: Text(p.name),
          subtitle: Text(
            [
              if (p.categoryName != null) p.categoryName!,
              if (p.hsn != null) 'HSN ${p.hsn}',
              'GST ${formatPct(p.gstRate)}',
            ].join(' · '),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (p.salesRate != null) Text(formatInr(p.salesRate)),
              if (!p.isService && p.currentStock != null)
                Text(
                  '${formatQty(p.currentStock)} ${p.unitCode ?? ''}',
                  style: TextStyle(
                    color: p.isLowStock ? Theme.of(context).colorScheme.error : null,
                    fontWeight: p.isLowStock ? FontWeight.bold : null,
                  ),
                ),
            ],
          ),
          onTap: () async {
            await context.push('/products/${p.id}');
            _controller.refresh();
          },
        ),
      ),
    );
  }
}

/// Product create/edit with GST preview (APP-PRD-02). Pops the saved [Product].
class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({super.key, this.id});
  final int? id;
  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  final _c = {
    for (final k in [
      'name',
      'description',
      'code',
      'barcode',
      'hsn',
      'purchase_rate',
      'sales_rate',
      'opening_qty',
      'opening_rate',
      'min_stock',
    ])
      k: TextEditingController(),
  };
  final _errors = ServerErrors();
  Category? _category;
  int? _pendingCategoryId;
  Unit? _unit;
  int? _pendingUnitId;
  Decimal? _gstRate;
  bool _service = false;
  bool _inclusive = false;
  bool _active = true;
  bool _loading = false;
  bool _saving = false;
  Object? _loadError;

  bool get _isEdit => widget.id != null;

  @override
  void initState() {
    super.initState();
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
      final p = await ref.read(productRepositoryProvider).get(widget.id!);
      String f(Decimal? d, [int places = 2]) => d == null ? '' : toApi(d, places);
      _c['name']!.text = p.name;
      _c['code']!.text = p.code ?? '';
      _c['description']!.text = p.description ?? '';
      _c['barcode']!.text = p.barcode ?? '';
      _c['hsn']!.text = p.hsn ?? '';
      _c['purchase_rate']!.text = f(p.purchaseRate);
      _c['sales_rate']!.text = f(p.salesRate);
      _c['opening_qty']!.text = p.openingQty == null ? '' : formatQty(p.openingQty);
      _c['opening_rate']!.text = f(p.openingRate);
      _c['min_stock']!.text = p.minStock == null ? '' : formatQty(p.minStock);
      _gstRate = p.gstRate;
      _service = p.isService;
      _inclusive = p.ratesIncludeTax;
      _active = p.isActive;
      _pendingCategoryId = p.categoryId;
      _pendingUnitId = p.unitId;
    } catch (e) {
      _loadError = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addCategory() async {
    final name = await promptText(context, title: 'New category', label: 'Category name', confirmLabel: 'Add');
    if (name == null || !mounted) return;
    final created = await runWithProgress(context, () => ref.read(categoryRepositoryProvider).create({'name': name}));
    if (created != null) {
      ref.invalidate(categoriesProvider);
      setState(() => _category = created);
    }
  }

  Future<void> _save() async {
    _errors.clear();
    if (!_form.currentState!.validate()) {
      setState(() {});
      return;
    }
    setState(() => _saving = true);
    String? m(String k, [int places = 2]) => _c[k]!.text.trim().isEmpty ? null : toApi(dec(_c[k]!.text), places);
    final body = <String, dynamic>{
      'name': _c['name']!.text.trim(),
      'code': _c['code']!.text.trim(),
      'description': _c['description']!.text.trim(),
      'barcode': _c['barcode']!.text.trim(),
      'category_id': _category?.id,
      'type': _service ? 'service' : 'goods',
      'unit_id': _unit?.id,
      'hsn_sac': _c['hsn']!.text.trim(),
      'gst_rate': toApi(_gstRate ?? d0),
      'purchase_rate': m('purchase_rate'),
      'sales_rate': m('sales_rate'),
      'rate_includes_tax': _inclusive,
      if (!_service) ...{
        'opening_qty': m('opening_qty', 3),
        'opening_rate': m('opening_rate'),
        'min_stock_alert': m('min_stock', 3),
      },
      'is_active': _active,
    };
    // Empty optional numbers are left out so the server uses its defaults.
    body.removeWhere((_, v) => v == null);
    try {
      final repo = ref.read(productRepositoryProvider);
      final saved = _isEdit ? await repo.update(widget.id!, body) : await repo.create(body);
      if (mounted) {
        showSnack(context, 'Product saved');
        context.pop(saved);
      }
    } catch (e) {
      if (mounted) {
        final msg = _errors.apply(e);
        setState(() {});
        showSnack(context, msg, error: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _preview() {
    final rate = decOrNull(_c['sales_rate']!.text);
    if (rate == null || _gstRate == null) return const SizedBox.shrink();
    final Decimal base;
    final Decimal total;
    if (_inclusive) {
      total = rate;
      base = round2(divide(rate * d100, d100 + _gstRate!));
    } else {
      base = rate;
      total = round2(rate + divide(rate * _gstRate!, d100));
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          'Sales rate ${formatInr(base)} + ${formatPct(_gstRate)} GST = ${formatInr(total)}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider);
    final units = ref.watch(unitsProvider);
    final rates = ratesWith(ref.watch(gstRatesProvider).value ?? kDefaultGstRates, _gstRate);
    if (_pendingCategoryId != null && categories.hasValue) {
      _category = categories.requireValue.where((c) => c.id == _pendingCategoryId).firstOrNull;
      _pendingCategoryId = null;
    }
    if (units.hasValue) {
      if (_pendingUnitId != null) {
        _unit = units.requireValue.where((u) => u.id == _pendingUnitId).firstOrNull;
        _pendingUnitId = null;
      } else if (_unit == null && !_isEdit && units.requireValue.isNotEmpty) {
        _unit = units.requireValue.where((u) => u.code.toUpperCase() == 'PCS').firstOrNull ?? units.requireValue.first;
      }
    }
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit product' : 'New product')),
      body: _loading
          ? const LoadingView()
          : _loadError != null
          ? ErrorView(error: _loadError!, onRetry: _load)
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Goods'), icon: Icon(Icons.inventory_2)),
                      ButtonSegment(value: true, label: Text('Service'), icon: Icon(Icons.design_services)),
                    ],
                    selected: {_service},
                    onSelectionChanged: (s) => setState(() => _service = s.first),
                  ),
                  AppTextField(
                    controller: _c['name']!,
                    label: 'Product name',
                    required: true,
                    capitalizeWords: true,
                    serverError: _errors['name'],
                  ),
                  AppTextField(
                    controller: _c['description']!,
                    label: 'Description',
                    maxLines: 3,
                    serverError: _errors['description'],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(controller: _c['code']!, label: 'Code / SKU', serverError: _errors['code']),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppTextField(
                          controller: _c['barcode']!,
                          label: 'Barcode',
                          serverError: _errors['barcode'],
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: AppDropdown<Category>(
                          label: 'Category',
                          value: _category,
                          items: categories.value ?? const [],
                          itemLabel: (c) => c.name,
                          onChanged: (c) => setState(() => _category = c),
                          serverError: _errors['category_id'],
                        ),
                      ),
                      IconButton(tooltip: 'New category', icon: const Icon(Icons.add), onPressed: _addCategory),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: AppDropdown<Unit>(
                          label: 'Unit',
                          required: true,
                          value: _unit,
                          items: units.value ?? const [],
                          itemLabel: (u) => u.code == u.name ? u.code : '${u.code} - ${u.name}',
                          onChanged: (u) => setState(() => _unit = u),
                          serverError: _errors['unit_id'],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppDropdown<Decimal>(
                          label: 'GST rate',
                          required: true,
                          value: rates.where((r) => r == _gstRate).firstOrNull,
                          items: rates,
                          itemLabel: formatPct,
                          onChanged: (r) => setState(() => _gstRate = r),
                          serverError: _errors['gst_rate'],
                        ),
                      ),
                    ],
                  ),
                  AppTextField(
                    controller: _c['hsn']!,
                    label: _service ? 'SAC code' : 'HSN code',
                    keyboardType: TextInputType.number,
                    maxLength: 8,
                    validator: Validators.hsn,
                    serverError: _errors['hsn_sac'],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: NumberField(
                          controller: _c['purchase_rate']!,
                          label: 'Purchase rate',
                          prefixText: '₹ ',
                          serverError: _errors['purchase_rate'],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: NumberField(
                          controller: _c['sales_rate']!,
                          label: 'Sales rate',
                          prefixText: '₹ ',
                          onChanged: (_) => setState(() {}),
                          serverError: _errors['sales_rate'],
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Rates include GST'),
                    value: _inclusive,
                    onChanged: (v) => setState(() => _inclusive = v),
                  ),
                  _preview(),
                  if (!_service) ...[
                    const SectionHeader('Stock'),
                    Row(
                      children: [
                        Expanded(
                          child: NumberField(
                            controller: _c['opening_qty']!,
                            label: 'Opening stock',
                            places: 3,
                            suffixText: _unit?.code,
                            serverError: _errors['opening_qty'],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: NumberField(
                            controller: _c['opening_rate']!,
                            label: 'Opening rate',
                            prefixText: '₹ ',
                            serverError: _errors['opening_rate'],
                          ),
                        ),
                      ],
                    ),
                    NumberField(
                      controller: _c['min_stock']!,
                      label: 'Minimum stock alert',
                      places: 3,
                      suffixText: _unit?.code,
                      serverError: _errors['min_stock_alert'],
                    ),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    value: _active,
                    onChanged: (v) => setState(() => _active = v),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _saving ? null : _save, child: const Text('Save')),
                ],
              ),
            ),
    );
  }
}

final _productProvider = FutureProvider.autoDispose.family<Product, int>(
  (ref, id) => ref.watch(productRepositoryProvider).get(id),
);
final _stockLedgerProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, int>(
  (ref, id) => ref.watch(ledgerExtrasProvider).productStockLedger(id),
);

/// Product detail with stock movements (APP-PRD-04); History and Delete in the ⋮ menu (APP-HIS-01, APP-UI-03).
class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({super.key, required this.id});
  final int id;

  Future<void> _delete(BuildContext context, WidgetRef ref, Product p) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete product?',
      message: 'Delete "${p.name}"?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final done = await runWithProgress(
      context,
      () => ref.read(productRepositoryProvider).delete(p.id).then((_) => true),
      success: 'Product deleted',
    );
    if (done == true && context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final product = ref.watch(_productProvider(id));
    final access = ref.watch(accessProvider);
    return AsyncView<Product>(
      value: product,
      onRetry: () => ref.invalidate(_productProvider(id)),
      builder: (p) => DefaultTabController(
        length: p.isService ? 1 : 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(p.name),
            bottom: p.isService
                ? null
                : const TabBar(
                    tabs: [
                      Tab(text: 'Info'),
                      Tab(text: 'Stock'),
                    ],
                  ),
            actions: [
              if (access.can('products.edit'))
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit),
                  onPressed: () async {
                    if (await context.push<Product>('/products/${p.id}/edit') != null) {
                      ref.invalidate(_productProvider(id));
                    }
                  },
                ),
              PopupMenuButton<String>(
                onSelected: (a) async {
                  switch (a) {
                    case 'history':
                      await openHistory(context, title: p.name, path: '/products/${p.id}/audit');
                    case 'stock':
                      await context.push('/reports/stock-register?product_id=${p.id}');
                    case 'delete':
                      await _delete(context, ref, p);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'history', child: Text('History')),
                  if (!p.isService && access.canOpen('/reports/stock-register'))
                    const PopupMenuItem(value: 'stock', child: Text('Stock register report')),
                  if (!access.can('products.delete'))
                    ...const <PopupMenuEntry<String>>[]
                  else if (p.canDelete)
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    )
                  else
                    const PopupMenuItem(enabled: false, child: Text('Used in vouchers, cannot be deleted')),
                ],
              ),
            ],
          ),
          body: TabBarView(
            children: [
              _info(context, p),
              if (!p.isService)
                AsyncView<Map<String, dynamic>>(
                  value: ref.watch(_stockLedgerProvider(id)),
                  onRetry: () => ref.invalidate(_stockLedgerProvider(id)),
                  builder: (body) {
                    final data = body['data'];
                    final rows = data is List
                        ? unwrapList(body)
                        : (data is Map ? data.cast<String, dynamic>().listOfMaps('entries') : <Map<String, dynamic>>[]);
                    if (rows.isEmpty) return const EmptyView(message: 'No stock movements yet');
                    final totalIn = sum(rows.map((r) => r.dec('qty_in')));
                    final totalOut = sum(rows.map((r) => r.dec('qty_out')));
                    return Column(
                      children: [
                        Expanded(child: _stockList(context, rows)),
                        TotalsBar(
                          count: rows.length,
                          countLabel: 'movements',
                          extra: ['In: ${formatQty(totalIn)}', 'Out: ${formatQty(totalOut)}'],
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _info(BuildContext context, Product p) {
    final unit = p.unitCode ?? '';
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        DetailHeader(
          pill: p.isService ? 'Service' : 'Goods',
          pillColor: p.isService ? Accents.purple : Accents.teal,
          meta: [p.code, p.categoryName].whereType<String>().where((x) => x.isNotEmpty).join(' · '),
          title: p.name,
          lines: [if (p.description != null && p.description!.isNotEmpty) p.description!],
          figure: p.isService
              ? (p.salesRate == null ? null : formatInr(p.salesRate))
              : '${formatQty(p.currentStock)} $unit',
          figureLabel: p.isService ? 'Sales rate' : 'Current stock',
          figureColor: !p.isService && p.isLowStock ? Accents.red : null,
          badges: [
            if (!p.isService && p.isLowStock) const StatusPill('LOW STOCK', color: Accents.red),
            if (!p.isActive) const StatusPill('INACTIVE', color: Accents.red),
          ],
        ),
        if (!p.isService)
          InfoSection(
            'Stock',
            color: Accents.green,
            rows: [
              ('Stock value', p.stockValue == null ? null : '${formatInr(p.stockValue)} (FIFO)'),
              ('Unit', p.unitCode),
              ('Min stock alert', p.minStock == null ? null : '${formatQty(p.minStock)} $unit'),
              (
                'Opening',
                p.openingQty == null
                    ? null
                    : '${formatQty(p.openingQty)} $unit'
                          '${p.openingRate == null ? '' : ' @ ${formatInr(p.openingRate)}'}',
              ),
            ],
          ),
        InfoSection(
          'Rates',
          color: Accents.purple,
          rows: [
            ('Sales rate', p.salesRate == null ? null : formatInr(p.salesRate)),
            ('Purchase rate', p.purchaseRate == null ? null : formatInr(p.purchaseRate)),
            ('Rates include GST', p.ratesIncludeTax ? 'Yes' : 'No'),
          ],
        ),
        InfoSection(
          'Tax',
          color: AristoColors.orange,
          rows: [
            (p.isService ? 'SAC' : 'HSN', p.hsn),
            ('GST rate', formatPct(p.gstRate)),
            ('Barcode', p.barcode),
            ('Status', p.isActive ? 'Active' : 'Inactive'),
          ],
        ),
      ],
    );
  }

  Widget _stockList(BuildContext context, List<Map<String, dynamic>> rows) => ListView.separated(
    itemCount: rows.length,
    separatorBuilder: (_, _) => const Divider(height: 1),
    itemBuilder: (c, i) {
      final r = rows[i];
      final inQty = r.dec('qty_in');
      final outQty = r.dec('qty_out');
      final type = r.strOrNull('voucher_type');
      return ListTile(
        title: Text('${voucherTypeLabel(type)} ${r.str('voucher_number')}'),
        subtitle: Text('${displayDate(r.dateOrNull('date'))} · ${r.str('party_name')}'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              inQty > Decimal.zero ? '+${formatQty(inQty)}' : '-${formatQty(outQty)}',
              style: TextStyle(color: inQty > Decimal.zero ? Colors.green.shade700 : null),
            ),
            if (r.decOrNull('balance_qty') != null)
              Text('Bal ${formatQty(r.dec('balance_qty'))}', style: Theme.of(c).textTheme.bodySmall),
          ],
        ),
        onTap: r.intOrNull('voucher_id') == null
            ? null
            : () => context.push('/vouchers/${voucherRouteKey(type)}/${r.intOf('voucher_id')}'),
      );
    },
  );
}

/// Category list with add/rename/delete (APP-PRD-03).
class CategoryListScreen extends ConsumerWidget {
  const CategoryListScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [Category? c]) async {
    final name = await promptText(
      context,
      title: c == null ? 'New category' : 'Rename category',
      label: 'Category name',
      confirmLabel: 'Save',
    );
    if (name == null || !context.mounted) return;
    final repo = ref.read(categoryRepositoryProvider);
    final ok = await runWithProgress(
      context,
      () => (c == null ? repo.create({'name': name}) : repo.update(c.id, {'name': name})).then((_) => true),
    );
    if (ok == true) ref.invalidate(categoriesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Product categories'),
      bottomNavigationBar: ref.watch(categoriesProvider).value == null
          ? null
          : TotalsBar(count: ref.watch(categoriesProvider).value!.length, countLabel: 'categories'),
      floatingActionButton: !access.can('products.create')
          ? null
          : FloatingActionButton(onPressed: () => _edit(context, ref), child: const Icon(Icons.add)),
      body: AsyncView<List<Category>>(
        value: ref.watch(categoriesProvider),
        onRetry: () => ref.invalidate(categoriesProvider),
        builder: (list) => list.isEmpty
            ? const EmptyView(message: 'No categories yet')
            : ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (c, i) {
                  final cat = list[i];
                  return ListTile(
                    title: Text(cat.name),
                    subtitle: Text('${cat.productCount} products'),
                    onTap: access.can('products.edit') ? () => _edit(context, ref, cat) : null,
                    trailing: !access.can('products.delete')
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final ok = await confirmDialog(
                                context,
                                title: 'Delete category?',
                                message: 'Delete "${cat.name}"?',
                                confirmLabel: 'Delete',
                                destructive: true,
                              );
                              if (!ok || !context.mounted) return;
                              final done = await runWithProgress(
                                context,
                                () => ref.read(categoryRepositoryProvider).delete(cat.id).then((_) => true),
                              );
                              if (done == true) ref.invalidate(categoriesProvider);
                            },
                          ),
                  );
                },
              ),
      ),
    );
  }
}
