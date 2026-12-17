import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/context/app_context.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';

/// Company settings (`GET/PUT /companies/{c}/settings`). Unknown keys are kept as-is.
class CompanySettings {
  const CompanySettings(this.raw);
  final Map<String, dynamic> raw;

  bool get roundOff => raw.boolOf('round_off', true);

  /// Uploaded payment QR image printed on invoices (Akash, 17 Dec).
  String? get invoiceQrUrl => raw.strOrNull('invoice_qr_url');
  bool get allowNegativeStock => raw.boolOf('allow_negative_stock');
  bool get ratesIncludeTax => raw.boolOf('rates_include_tax');
  String get registrationType => raw.str('gst_registration_type', 'regular');
  bool get isUnregistered => registrationType == 'unregistered';
  String get invoiceTemplate => raw.str('invoice_template', raw.str('default_template', 'classic'));
  int? get defaultSalesLedgerId => raw.intOrNull('default_sales_ledger_id');
  int? get defaultPurchaseLedgerId => raw.intOrNull('default_purchase_ledger_id');
  String? get terms => raw.strOrNull('invoice_terms') ?? raw.strOrNull('terms');
  String? get whatsappTemplate => raw.strOrNull('whatsapp_message') ?? raw.strOrNull('whatsapp_message_template');
  bool get showDiscount => raw.boolOf('show_discount_column', raw.boolOf('show_discount', true));
  bool get showHsn => raw.boolOf('show_hsn', true);

  CompanySettings copyWith(Map<String, dynamic> changes) => CompanySettings({...raw, ...changes});
}

class CompanySettingsController extends AsyncNotifier<CompanySettings> {
  @override
  Future<CompanySettings> build() async {
    final scope = ref.watch(companyScopeProvider);
    try {
      return CompanySettings(await ref.watch(apiClientProvider).getData(scope.path('/settings')));
    } catch (_) {
      // Settings are optional for most screens; fall back to defaults.
      return const CompanySettings({});
    }
  }

  Future<void> save(Map<String, dynamic> changes) async {
    final scope = ref.read(companyScopeProvider);
    final updated = await ref.read(apiClientProvider).putData(scope.path('/settings'), data: changes);
    state = AsyncData(CompanySettings(updated.isEmpty ? {...?state.value?.raw, ...changes} : updated));
  }

  /// `POST /companies/{c}/invoice-qr` (multipart `qr`), then reload settings.
  Future<void> uploadQr(File file) async {
    final scope = ref.read(companyScopeProvider);
    await ref.read(apiClientProvider).upload(scope.path('/invoice-qr'), 'qr', file);
    ref.invalidateSelf();
    await future;
  }

  Future<void> removeQr() async {
    final scope = ref.read(companyScopeProvider);
    await ref.read(apiClientProvider).delete(scope.path('/invoice-qr'));
    ref.invalidateSelf();
    await future;
  }
}

final companySettingsProvider = AsyncNotifierProvider<CompanySettingsController, CompanySettings>(
  CompanySettingsController.new,
);
