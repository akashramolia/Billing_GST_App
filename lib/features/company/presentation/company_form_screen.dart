import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/token_store.dart';
import '../../../core/auth/session.dart';
import '../../../core/context/app_context.dart';
import '../../../core/files/pick_file.dart';
import '../../../core/lookups/gstin_lookup.dart';
import '../../../core/lookups/lookups.dart';
import '../../../core/network/json.dart';
import '../../../core/validators/validators.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../data/company.dart';
import '../data/company_repository.dart';

/// Create or edit a company (APP-COM-03, APP-COM-04).
class CompanyFormScreen extends ConsumerStatefulWidget {
  const CompanyFormScreen({super.key, this.companyId});
  final int? companyId;

  @override
  ConsumerState<CompanyFormScreen> createState() => _CompanyFormScreenState();
}

class _CompanyFormScreenState extends ConsumerState<CompanyFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _gstin = TextEditingController();
  final _pan = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  final _pincode = TextEditingController();
  final _errors = ServerErrors();
  IndianState? _state;
  int? _pendingStateId;
  DateTime _fyStart = FinancialYear.fyStartFor(DateTime.now());
  File? _logo;
  String? _logoUrl;
  bool _loading = false;
  bool _saving = false;
  Object? _loadError;

  bool get _isEdit => widget.companyId != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final c = await ref.read(companyRepositoryProvider).get(widget.companyId!);
      _name.text = c.name;
      _address.text = c.address ?? '';
      _city.text = c.city ?? '';
      _gstin.text = c.gstin ?? '';
      _pan.text = c.pan ?? '';
      _mobile.text = c.mobile ?? '';
      _email.text = c.email ?? '';
      _pincode.text = c.pincode ?? '';
      _logoUrl = c.logoUrl;
      _pendingStateId = c.stateId;
    } catch (e) {
      _loadError = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    for (final c in [_name, _address, _city, _gstin, _pan, _mobile, _email, _pincode]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onGstinChanged(String v, List<IndianState> states) {
    final g = v.trim().toUpperCase();
    if (g.length >= 12 && _pan.text.isEmpty) _pan.text = Validators.panFromGstin(g) ?? '';
    if (g.length >= 2 && _state == null) {
      final s = stateByCode(states, g.substring(0, 2));
      if (s != null) setState(() => _state = s);
    }
  }

  void _onFetched(GstinDetails d, List<IndianState> states) {
    d.fillInto(nameField: _name, addressField: _address, cityField: _city, pincodeField: _pincode, panField: _pan);
    setState(() => _state = stateById(states, d.stateId) ?? _state);
  }

  Future<void> _pickLogo() async {
    final file = await pickLocalFile(['png', 'jpg', 'jpeg']);
    if (file == null) return;
    if (await file.length() > 1024 * 1024) {
      if (mounted) showSnack(context, 'Logo must be 1 MB or smaller', error: true);
      return;
    }
    setState(() => _logo = file);
  }

  Future<void> _save() async {
    _errors.clear();
    if (!_form.currentState!.validate()) {
      setState(() {});
      return;
    }
    setState(() => _saving = true);
    final body = {
      'name': _name.text.trim(),
      'address': _address.text.trim(),
      'city': _city.text.trim(),
      'state_id': _state?.id,
      'gstin': _gstin.text.trim().toUpperCase(),
      'pan': _pan.text.trim().toUpperCase(),
      'mobile': _mobile.text.trim(),
      'email': _email.text.trim(),
      'pincode': _pincode.text.trim(),
      if (!_isEdit) 'books_begin_date': apiDate(_fyStart),
    };
    try {
      final repo = ref.read(companyRepositoryProvider);
      final Company saved = _isEdit ? await repo.update(widget.companyId!, body) : await repo.create(body);
      if (_logo != null) {
        try {
          await repo.uploadLogo(saved.id, _logo!);
        } catch (e) {
          if (mounted) showSnack(context, 'Company saved, but logo upload failed: ${_errors.apply(e)}', error: true);
        }
      }
      ref.invalidate(companiesProvider);
      if (!_isEdit) ref.read(sessionProvider.notifier).refreshUser();
      final ctx = ref.read(appContextProvider).value;
      if (!_isEdit && ctx?.company == null) {
        await ref.read(appContextProvider.notifier).reload(selectCompanyId: saved.id);
      } else if (ctx?.company?.id == saved.id) {
        await ref.read(appContextProvider.notifier).reload();
      }
      if (mounted) {
        showSnack(context, _isEdit ? 'Company updated' : 'Company created');
        if (context.canPop()) context.pop(saved);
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

  @override
  Widget build(BuildContext context) {
    final states = ref.watch(statesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit company' : 'New company')),
      body: _loading
          ? const LoadingView()
          : _loadError != null
          ? ErrorView(error: _loadError!, onRetry: _load)
          : AsyncView<List<IndianState>>(
              value: states,
              onRetry: () => ref.invalidate(statesProvider),
              builder: (list) {
                if (_pendingStateId != null) {
                  _state = stateById(list, _pendingStateId);
                  _pendingStateId = null;
                }
                return Form(
                  key: _form,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Center(
                        child: InkWell(
                          onTap: _pickLogo,
                          child: CircleAvatar(
                            radius: 40,
                            backgroundImage: _logo != null
                                ? FileImage(_logo!)
                                : (_logoUrl != null
                                      ? authNetworkImage(_logoUrl!, ref.read(tokenStoreProvider).current)
                                      : null),
                            child: _logo == null && _logoUrl == null ? const Icon(Icons.add_a_photo) : null,
                          ),
                        ),
                      ),
                      const Center(
                        child: Padding(padding: EdgeInsets.all(4), child: Text('Logo (PNG/JPG, max 1 MB)')),
                      ),
                      AppTextField(
                        controller: _name,
                        label: 'Company name',
                        required: true,
                        capitalizeWords: true,
                        maxLength: 150,
                        serverError: _errors['name'],
                      ),
                      AppTextField(
                        controller: _address,
                        label: 'Address',
                        required: true,
                        maxLines: 3,
                        serverError: _errors['address'],
                      ),
                      AppTextField(
                        controller: _city,
                        label: 'City',
                        capitalizeWords: true,
                        serverError: _errors['city'],
                      ),
                      AppDropdown<IndianState>(
                        label: 'State',
                        required: true,
                        value: _state,
                        items: list,
                        itemLabel: (s) => '${s.name} (${s.code})',
                        onChanged: (s) => setState(() => _state = s),
                        serverError: _errors['state_id'],
                      ),
                      AppTextField(
                        controller: _gstin,
                        label: 'GSTIN',
                        upperCase: true,
                        maxLength: 15,
                        hint: 'Leave empty if not registered',
                        onChanged: (v) => _onGstinChanged(v, list),
                        suffixIcon: GstinFetchButton(gstin: _gstin, onFetched: (d) => _onFetched(d, list)),
                        validator: (v) => Validators.gstin(v, stateCode: _state?.code),
                        serverError: _errors['gstin'],
                      ),
                      AppTextField(
                        controller: _pan,
                        label: 'PAN',
                        upperCase: true,
                        maxLength: 10,
                        validator: (v) {
                          final e = Validators.pan(v);
                          if (e != null) return e;
                          final fromG = Validators.panFromGstin(_gstin.text);
                          if (fromG != null &&
                              _gstin.text.trim().length == 15 &&
                              v!.trim().isNotEmpty &&
                              v.trim().toUpperCase() != fromG) {
                            return 'PAN must match the GSTIN ($fromG)';
                          }
                          return null;
                        },
                        serverError: _errors['pan'],
                      ),
                      AppTextField(
                        controller: _mobile,
                        label: 'Mobile',
                        keyboardType: TextInputType.phone,
                        maxLength: 10,
                        validator: Validators.mobile,
                        serverError: _errors['mobile'],
                      ),
                      AppTextField(
                        controller: _email,
                        label: 'Email',
                        keyboardType: TextInputType.emailAddress,
                        validator: Validators.email,
                        serverError: _errors['email'],
                      ),
                      AppTextField(
                        controller: _pincode,
                        label: 'Pincode',
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        validator: Validators.pincode,
                        serverError: _errors['pincode'],
                      ),
                      if (!_isEdit)
                        DateField(
                          label: 'Books begin from (financial year start)',
                          value: _fyStart,
                          onChanged: (d) => setState(() => _fyStart = d ?? _fyStart),
                          serverError: _errors['fy_start_date'],
                        ),
                      const SizedBox(height: 16),
                      FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save')),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
