import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/token_store.dart';

import '../../../core/files/pick_file.dart';

import '../../../app/theme.dart';
import '../../../app/theme_controller.dart';
import '../../../core/auth/session.dart';
import '../../../core/config/env.dart';
import '../../../core/context/app_context.dart';
import '../../../core/lookups/lookups.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/data/company.dart';
import '../../company/data/company_repository.dart';
import '../../company/presentation/company_screens.dart';
import '../../masters/data/master_repositories.dart';
import '../../masters/data/models.dart';
import '../../vouchers/data/voucher.dart';
import '../data/company_settings.dart';

/// Settings menu (APP-SET-01).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value;
    final primary = Theme.of(context).colorScheme.primary;
    NavRow tile(IconData i, String t, String route, Color c, [String? sub]) =>
        NavRow(icon: i, title: t, subtitle: sub, color: c, onTap: () => context.push(route));
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Tools & utilities'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          CardSection(
            'Tools & utilities',
            color: Accents.green,
            children: [
              tile(Icons.format_list_numbered, 'Invoice & voucher numbering', '/settings/numbering', Accents.purple),
              tile(
                Icons.upload_file_outlined,
                'Import from Excel',
                '/settings/import',
                Accents.green,
                'Clients, suppliers, products, ledgers',
              ),
              tile(
                Icons.upload_file_outlined,
                'Import sales (XML)',
                '/settings/import-sales-xml',
                Accents.green,
                'Sales bills from your accounting software',
              ),
              tile(
                Icons.backup_outlined,
                'Backup & Excel export',
                '/settings/backup',
                Accents.teal,
                'Download company data',
              ),
            ],
          ),
          CardSection(
            'Company & settings',
            children: [
              tile(
                Icons.business_outlined,
                'Company details',
                '/companies/${ref.watch(appContextProvider).value?.company?.id}/edit',
                primary,
                'Name, GSTIN, address, logo',
              ),
              tile(
                Icons.calendar_month_outlined,
                'Financial years',
                '/settings/financial-years',
                Accents.green,
                'April to March, lock old years',
              ),
              tile(
                Icons.lock_outline,
                'Month lock',
                '/settings/month-lock',
                Accents.red,
                'Stop changes to bills of a finished month',
              ),
              tile(
                Icons.receipt_outlined,
                'Invoice design & printing',
                '/settings/invoice',
                AristoColors.orange,
                'Classic, Modern or Compact',
              ),
              tile(
                Icons.percent,
                'GST & stock settings',
                '/settings/gst',
                Accents.teal,
                'Round off, negative stock, default ledgers',
              ),
            ],
          ),
          CardSection(
            'Account',
            color: Accents.purple,
            children: [
              tile(Icons.person_outline, 'Profile & account', '/settings/profile', Accents.purple, user?.email),
              tile(
                Icons.password,
                'Change password',
                '/settings/password',
                Accents.purple,
                'Or email yourself a reset link',
              ),
              tile(Icons.business_center_outlined, 'Manage companies', '/companies', primary),
            ],
          ),
          CardSection(
            'App',
            color: AristoColors.orange,
            children: [
              NavRow(
                icon: Icons.palette_outlined,
                title: 'Theme',
                subtitle: ref.watch(themeProvider).label,
                color: AristoColors.orange,
                onTap: () => showThemePicker(context, ref),
              ),
              NavRow(
                icon: Icons.info_outline,
                title: 'About',
                subtitle: '${Env.appName} 0.1.0',
                color: Accents.teal,
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: Env.appName,
                  applicationVersion: '0.1.0',
                  applicationLegalese:
                      'GST billing and accounting for Indian businesses.\nSupport: info.aristo.org@gmail.com',
                ),
              ),
              NavRow(
                icon: Icons.logout,
                title: 'Log out',
                subtitle: user?.email,
                destructive: true,
                trailing: const SizedBox.shrink(),
                onTap: () => confirmLogout(context, ref),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Financial years: list, select, create next, lock/unlock (APP-SET-01).
class FinancialYearsScreen extends ConsumerWidget {
  const FinancialYearsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctx = ref.watch(appContextProvider).value;
    final company = ctx?.company;
    if (company == null) return const Scaffold(body: LoadingView());
    final repo = ref.read(companyRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Financial years')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Next year'),
        onPressed: () async {
          final latest = ctx!.years.isEmpty
              ? null
              : ctx.years.reduce((a, b) => a.startDate.isAfter(b.startDate) ? a : b);
          final start = latest == null
              ? FinancialYear.fyStartFor(DateTime.now())
              : DateTime(latest.startDate.year + 1, 4, 1);
          final label = FinancialYear.fyLabel(start);
          final ok = await confirmDialog(
            context,
            title: 'Create FY $label?',
            message: 'Closing balances carry forward as opening balances. Numbering restarts from 1.',
            confirmLabel: 'Create',
          );
          if (!ok || !context.mounted) return;
          final done = await runWithProgress(
            context,
            () => repo.createFinancialYear(company.id, {'start_date': apiDate(start)}).then((_) => true),
            success: 'FY $label created',
          );
          if (done == true) await ref.read(appContextProvider.notifier).reload();
        },
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          CardSection(
            'Financial years',
            count: ctx!.years.length,
            children: [
              for (final y in ctx.years)
                NavRow(
                  icon: y.isLocked ? Icons.lock_outline : Icons.calendar_month_outlined,
                  color: y.id == ctx.fy?.id ? Theme.of(context).colorScheme.primary : AristoColors.muted,
                  title: 'FY ${y.label}',
                  subtitle: [
                    '${displayDate(y.startDate)} to ${displayDate(y.endDate)}',
                    if (y.id == ctx.fy?.id) 'Working year',
                    if (y.isLocked) 'Locked',
                  ].join(' · '),
                  onTap: () => ref.read(appContextProvider.notifier).selectFy(y),
                  trailing: TextButton(
                    child: Text(y.isLocked ? 'Unlock' : 'Lock'),
                    onPressed: () async {
                      final ok = await confirmDialog(
                        context,
                        title: '${y.isLocked ? 'Unlock' : 'Lock'} FY ${y.label}?',
                        message: y.isLocked
                            ? 'Vouchers in this year can be created, edited and cancelled again.'
                            : 'No voucher dated in this year can be created, edited or cancelled until unlocked.',
                        confirmLabel: y.isLocked ? 'Unlock' : 'Lock',
                      );
                      if (!ok || !context.mounted) return;
                      final done = await runWithProgress(
                        context,
                        () => repo.setFyLock(company.id, y.id, !y.isLocked).then((_) => true),
                      );
                      if (done == true) await ref.read(appContextProvider.notifier).reload();
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class VoucherSeries {
  const VoucherSeries(this.raw);
  final Map<String, dynamic> raw;
  int get id => raw.intOf('id');
  String get type => raw.str('voucher_type', raw.str('type'));
  String get name => raw.str('name', 'Default');
  String get prefix => raw.str('prefix');
  String get suffix => raw.str('suffix');
  int get start => raw.intOf('next_number', raw.intOf('start_number', 1));
  int get padding => raw.intOf('padding', raw.intOf('zero_padding', 4));
  bool get isDefault => raw.boolOf('is_default');
  String get preview =>
      raw.str('preview', '$prefix${(raw.intOf('next_number', start)).toString().padLeft(padding, '0')}$suffix');
}

final _seriesProvider = FutureProvider.autoDispose<List<VoucherSeries>>((ref) async {
  final scope = ref.watch(companyScopeProvider);
  final list = await ref
      .watch(apiClientProvider)
      .getList(scope.path('/voucher-series'), query: {'financial_year_id': scope.fy.id});
  return list.map(VoucherSeries.new).toList();
});

/// Numbering series per voucher type (APP-SET-02).
class NumberingScreen extends ConsumerWidget {
  const NumberingScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, VoucherSeries? s) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SeriesForm(series: s),
    );
    if (saved == true) ref.invalidate(_seriesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: const CompanyAppBar(title: 'Numbering'),
    floatingActionButton: FloatingActionButton(
      onPressed: () => _edit(context, ref, null),
      child: const Icon(Icons.add),
    ),
    body: AsyncView<List<VoucherSeries>>(
      value: ref.watch(_seriesProvider),
      onRetry: () => ref.invalidate(_seriesProvider),
      builder: (list) => ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Text(
              'Numbers are unique per company and financial year and are given by the server when you save.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AristoColors.muted),
            ),
          ),
          CardSection(
            'Series',
            count: list.length,
            color: Accents.purple,
            children: [
              for (final (i, s) in list.indexed)
                NavRow(
                  icon: Icons.format_list_numbered,
                  color: Accents.at(context, i),
                  title: '${VoucherType.fromKey(s.type)?.label ?? s.type} · ${s.name}',
                  subtitle: 'Next: ${s.preview}${s.isDefault ? ' · default' : ''}',
                  trailing: const Icon(Icons.edit_outlined, size: 20, color: AristoColors.muted),
                  onTap: () => _edit(context, ref, s),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _SeriesForm extends ConsumerStatefulWidget {
  const _SeriesForm({this.series});
  final VoucherSeries? series;
  @override
  ConsumerState<_SeriesForm> createState() => _SeriesFormState();
}

class _SeriesFormState extends ConsumerState<_SeriesForm> {
  late final _name = TextEditingController(text: widget.series?.name ?? '');
  late final _prefix = TextEditingController(text: widget.series?.prefix ?? '');
  late final _suffix = TextEditingController(text: widget.series?.suffix ?? '');
  late final _start = TextEditingController(text: '${widget.series?.start ?? 1}');
  late final _padding = TextEditingController(text: '${widget.series?.padding ?? 4}');
  late String _type = widget.series?.type ?? VoucherType.sales.key;
  late bool _default = widget.series?.isDefault ?? false;
  final _errors = ServerErrors();

  @override
  void dispose() {
    for (final c in [_name, _prefix, _suffix, _start, _padding]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _preview =>
      '${_prefix.text}${(int.tryParse(_start.text) ?? 1).toString().padLeft(int.tryParse(_padding.text) ?? 4, '0')}${_suffix.text}';

  Future<void> _save() async {
    final scope = ref.read(companyScopeProvider);
    final api = ref.read(apiClientProvider);
    final body = {
      'voucher_type': _type,
      'name': _name.text.trim().isEmpty ? 'Default' : _name.text.trim(),
      'prefix': _prefix.text,
      'suffix': _suffix.text,
      'next_number': int.tryParse(_start.text) ?? 1,
      'padding': int.tryParse(_padding.text) ?? 4,
      'is_default': _default,
      'financial_year_id': scope.fy.id,
    };
    try {
      if (widget.series == null) {
        await api.postData(scope.path('/voucher-series'), data: body);
      } else {
        await api.putData(scope.path('/voucher-series/${widget.series!.id}'), data: body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        final m = _errors.apply(e);
        setState(() {});
        showSnack(context, m, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.all(16),
      children: [
        Text(widget.series == null ? 'New series' : 'Edit series', style: Theme.of(context).textTheme.titleMedium),
        AppDropdown<String>(
          label: 'Voucher type',
          value: _type,
          items: [for (final t in VoucherType.values) t.key],
          itemLabel: (k) => VoucherType.fromKey(k)?.label ?? k,
          onChanged: widget.series == null ? (v) => setState(() => _type = v ?? _type) : null,
        ),
        AppTextField(controller: _name, label: 'Series name', hint: 'e.g. Default, Cash'),
        Row(
          children: [
            Expanded(
              child: AppTextField(
                controller: _prefix,
                label: 'Prefix',
                hint: 'INV/26-27/',
                onChanged: (_) => setState(() {}),
                serverError: _errors['prefix'],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppTextField(controller: _suffix, label: 'Suffix', onChanged: (_) => setState(() {})),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: NumberField(
                controller: _start,
                label: 'Start number',
                places: 0,
                onChanged: (_) => setState(() {}),
                serverError: _errors['next_number'],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: NumberField(controller: _padding, label: 'Digits', places: 0, onChanged: (_) => setState(() {})),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Default series for this type'),
          value: _default,
          onChanged: (v) => setState(() => _default = v),
        ),
        Text('Preview: $_preview', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 12),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    ),
  );
}

/// Invoice design, terms and print options (APP-SET-03).
class InvoiceSettingsScreen extends ConsumerStatefulWidget {
  const InvoiceSettingsScreen({super.key});
  @override
  ConsumerState<InvoiceSettingsScreen> createState() => _InvoiceSettingsScreenState();
}

class _InvoiceSettingsScreenState extends ConsumerState<InvoiceSettingsScreen> {
  final _terms = TextEditingController();
  final _whatsapp = TextEditingController();
  final _upi = TextEditingController();
  final _bank = TextEditingController();
  final _signatory = TextEditingController();
  String? _template;
  bool _showDiscount = true;
  bool _showHsn = true;
  bool _init = false;

  @override
  void dispose() {
    _terms.dispose();
    _whatsapp.dispose();
    _upi.dispose();
    _bank.dispose();
    _signatory.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await runWithProgress(
      context,
      () => ref.read(companySettingsProvider.notifier).save({
        'invoice_template': _template,
        'invoice_terms': _terms.text,
        'whatsapp_message': _whatsapp.text,
        'upi_id': _upi.text.trim(),
        'bank_details': _bank.text.trim(),
        'signatory': _signatory.text.trim(),
        'show_discount_column': _showDiscount,
        'show_hsn': _showHsn,
      }),
      success: 'Invoice settings saved',
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(companySettingsProvider);
    final templates = ref.watch(invoiceTemplatesProvider).value ?? kDefaultInvoiceTemplates;
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Invoice design'),
      body: AsyncView<CompanySettings>(
        value: settings,
        onRetry: () => ref.invalidate(companySettingsProvider),
        builder: (s) {
          if (!_init) {
            _init = true;
            _template = s.invoiceTemplate;
            _terms.text = s.terms ?? '';
            _whatsapp.text = s.whatsappTemplate ?? '';
            _upi.text = s.raw.str('upi_id');
            _bank.text = s.raw.str('bank_details');
            _signatory.text = s.raw.str('signatory');
            _showDiscount = s.showDiscount;
            _showHsn = s.showHsn;
          }
          const pad = EdgeInsets.fromLTRB(14, 8, 14, 8);
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              CardSection(
                'Default design',
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                children: [
                  RadioGroup<String>(
                    groupValue: _template,
                    onChanged: (v) => setState(() => _template = v),
                    child: Column(
                      children: [
                        for (final t in templates)
                          RadioListTile<String>(
                            contentPadding: EdgeInsets.zero,
                            value: t.key,
                            title: Text(t.name),
                            secondary: t.previewUrl == null
                                ? null
                                : Image.network(t.previewUrl!, width: 48, errorBuilder: (_, _, _) => const SizedBox()),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              CardSection(
                'Columns',
                color: Accents.green,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show discount column'),
                    value: _showDiscount,
                    onChanged: (v) => setState(() => _showDiscount = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show HSN column'),
                    value: _showHsn,
                    onChanged: (v) => setState(() => _showHsn = v),
                  ),
                ],
              ),
              CardSection(
                'Payment details',
                color: AristoColors.orange,
                padding: pad,
                children: [
                  AppTextField(controller: _upi, label: 'UPI ID (printed as QR on invoice)'),
                  _QrUploadTile(url: s.invoiceQrUrl),
                  AppTextField(controller: _bank, label: 'Bank details (printed on invoice)', maxLines: 3),
                ],
              ),
              CardSection(
                'Printing',
                color: Accents.purple,
                padding: pad,
                children: [
                  AppTextField(controller: _signatory, label: 'Authorised signatory', capitalizeWords: true),
                  AppTextField(controller: _terms, label: 'Terms & conditions', maxLines: 4),
                ],
              ),
              CardSection(
                'WhatsApp',
                color: Accents.teal,
                padding: pad,
                children: [
                  AppTextField(
                    controller: _whatsapp,
                    label: 'WhatsApp message',
                    maxLines: 3,
                    hint: 'Use {party}, {number}, {date}, {amount}',
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: FilledButton(onPressed: _save, child: const Text('Save')),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Upload / replace / remove the payment QR image shown on invoices (APP-SET-07).
class _QrUploadTile extends ConsumerWidget {
  const _QrUploadTile({required this.url});
  final String? url;

  Future<void> _upload(BuildContext context, WidgetRef ref) async {
    final file = await pickLocalFile(['png', 'jpg', 'jpeg']);
    if (file == null) return;
    final tooBig = await file.length() > 2 * 1024 * 1024;
    if (!context.mounted) return;
    if (tooBig) {
      showSnack(context, 'Please pick an image under 2 MB', error: true);
      return;
    }
    await runWithProgress(
      context,
      () => ref.read(companySettingsProvider.notifier).uploadQr(file),
      success: 'QR code uploaded',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final token = ref.read(tokenStoreProvider).current;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: EdgeInsets.zero,
        child: Row(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(8),
              ),
              clipBehavior: Clip.antiAlias,
              child: url == null
                  ? const Icon(Icons.qr_code_2, size: 40)
                  : Image(
                      image: authNetworkImage(url!, token),
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Payment QR code', style: TextStyle(fontWeight: FontWeight.w600)),
                  const Text('Upload your QR image (PNG/JPG). It is printed on every invoice design.'),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.upload),
                        label: Text(url == null ? 'Upload' : 'Replace'),
                        onPressed: () => _upload(context, ref),
                      ),
                      if (url != null)
                        TextButton.icon(
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Remove'),
                          onPressed: () async {
                            if (!await confirmDialog(
                              context,
                              title: 'Remove QR code?',
                              message: 'Invoices will no longer show it.',
                              confirmLabel: 'Remove',
                              destructive: true,
                            )) {
                              return;
                            }
                            if (!context.mounted) return;
                            await runWithProgress(
                              context,
                              () => ref.read(companySettingsProvider.notifier).removeQr(),
                              success: 'QR code removed',
                            );
                          },
                        ),
                    ],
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

/// GST configuration, round-off, negative stock, default ledgers (APP-SET-04).
class GstSettingsScreen extends ConsumerStatefulWidget {
  const GstSettingsScreen({super.key});
  @override
  ConsumerState<GstSettingsScreen> createState() => _GstSettingsScreenState();
}

class _GstSettingsScreenState extends ConsumerState<GstSettingsScreen> {
  String _regType = 'regular';
  bool _roundOff = true;
  bool _negative = false;
  bool _inclusive = false;
  int? _salesLedger;
  int? _purchaseLedger;
  bool _init = false;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(companySettingsProvider);
    final sales = ref.watch(salesLedgersProvider).value ?? const <Ledger>[];
    final purchase = ref.watch(purchaseLedgersProvider).value ?? const <Ledger>[];
    return Scaffold(
      appBar: const CompanyAppBar(title: 'GST & stock'),
      body: AsyncView<CompanySettings>(
        value: settings,
        onRetry: () => ref.invalidate(companySettingsProvider),
        builder: (s) {
          if (!_init) {
            _init = true;
            _regType = s.registrationType;
            _roundOff = s.roundOff;
            _negative = s.allowNegativeStock;
            _inclusive = s.ratesIncludeTax;
            _salesLedger = s.defaultSalesLedgerId;
            _purchaseLedger = s.defaultPurchaseLedgerId;
          }
          const pad = EdgeInsets.fromLTRB(14, 10, 14, 4);
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              CardSection(
                'GST',
                padding: pad,
                children: [
                  AppDropdown<String>(
                    label: 'GST registration',
                    value: _regType,
                    items: const ['regular', 'unregistered'],
                    itemLabel: (v) => v == 'regular' ? 'Regular (GSTIN)' : 'Unregistered (Bill of Supply, no tax)',
                    onChanged: (v) => setState(() => _regType = v ?? _regType),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('New products: rates include GST'),
                    value: _inclusive,
                    onChanged: (v) => setState(() => _inclusive = v),
                  ),
                ],
              ),
              CardSection(
                'Invoice & stock',
                color: Accents.green,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Round off invoice totals'),
                    subtitle: const Text('To the nearest rupee'),
                    value: _roundOff,
                    onChanged: (v) => setState(() => _roundOff = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Allow negative stock'),
                    subtitle: const Text('Off: a sale cannot exceed the stock on hand'),
                    value: _negative,
                    onChanged: (v) => setState(() => _negative = v),
                  ),
                ],
              ),
              CardSection(
                'Default ledgers',
                color: AristoColors.orange,
                padding: pad,
                children: [
                  AppDropdown<int>(
                    label: 'Default sales ledger',
                    value: _salesLedger,
                    items: [for (final l in sales) l.id],
                    itemLabel: (id) => sales.where((l) => l.id == id).firstOrNull?.name ?? '',
                    onChanged: (v) => setState(() => _salesLedger = v),
                  ),
                  AppDropdown<int>(
                    label: 'Default purchase ledger',
                    value: _purchaseLedger,
                    items: [for (final l in purchase) l.id],
                    itemLabel: (id) => purchase.where((l) => l.id == id).firstOrNull?.name ?? '',
                    onChanged: (v) => setState(() => _purchaseLedger = v),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Text(
                  'GST rates (0, 5, 12, 18, 28%) come from the server and update automatically.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AristoColors.muted),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: FilledButton(
                  onPressed: () => runWithProgress(
                    context,
                    () => ref.read(companySettingsProvider.notifier).save({
                      'gst_registration_type': _regType,
                      'round_off': _roundOff,
                      'allow_negative_stock': _negative,
                      'rates_include_tax': _inclusive,
                      'default_sales_ledger_id': _salesLedger,
                      'default_purchase_ledger_id': _purchaseLedger,
                    }),
                    success: 'Settings saved',
                  ),
                  child: const Text('Save'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Backup info and company data export (APP-SET-06).
class BackupScreen extends ConsumerWidget {
  const BackupScreen({super.key});

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final scope = ref.read(companyScopeProvider);
    final api = ref.read(apiClientProvider);
    final started = await runWithProgress(context, () => api.postData(scope.path('/backup-export')));
    if (started == null || !context.mounted) return;
    final id = started.intOrNull('export_id') ?? started.intOrNull('id');
    if (id == null) return;
    // Poll a few times; large exports finish in the background and can be downloaded later.
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(const Duration(seconds: 3));
      final s = await api.getData('/exports/$id');
      final url = s.strOrNull('url');
      if (url != null) {
        if (context.mounted) {
          await showDialog<void>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Backup ready'),
              content: SelectableText('Download link (valid 24 hours):\n$url'),
              actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
            ),
          );
        }
        return;
      }
      if (s.str('status') == 'failed') break;
    }
    if (context.mounted) showSnack(context, 'Export is still running. Try again in a few minutes.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: const CompanyAppBar(title: 'Backup & export'),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const CardSection(
          'Automatic backup',
          color: Accents.green,
          children: [
            NavRow(
              icon: Icons.cloud_done_outlined,
              color: Accents.green,
              title: 'Daily backup is on',
              subtitle: 'All your data is backed up on our server every day. To restore, contact support.',
            ),
          ],
        ),
        CardSection(
          'Export',
          children: [
            NavRow(
              icon: Icons.download_outlined,
              title: 'Download company data (ZIP)',
              subtitle: 'You get a download link, valid for 24 hours',
              onTap: () => _export(context, ref),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text(
            'Every report can also be exported to PDF or Excel from its screen.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AristoColors.muted),
          ),
        ),
      ],
    ),
  );
}

/// Theme picker sheet. The same theme names are offered on the web panel.
Future<void> showThemePicker(BuildContext context, WidgetRef ref) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (ctx) => Consumer(
    builder: (ctx, ref, _) {
      final current = ref.watch(themeProvider);
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Choose a theme')),
            for (final t in AppThemeKey.values)
              ListTile(
                leading: _ThemeSwatch(t),
                title: Text(t.label + (t == AppThemeKey.fallback ? ' (default)' : '')),
                trailing: t == current ? Icon(Icons.check_circle, color: Theme.of(ctx).colorScheme.primary) : null,
                onTap: () {
                  ref.read(themeProvider.notifier).select(t);
                  Navigator.pop(ctx);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  ),
);

class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch(this.t);
  final AppThemeKey t;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: t.brightness == Brightness.dark ? AristoColors.black : Colors.white,
      border: Border.all(color: t.primary, width: 3),
    ),
    alignment: Alignment.center,
    child: Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(shape: BoxShape.circle, color: t.accent),
    ),
  );
}
