import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';
import '../data/gst_portal.dart';

/// Tools → E-way bill login / E-invoice login (APP-EWB-02). The server keeps the password encrypted.
class PortalLoginsScreen extends ConsumerWidget {
  const PortalLoginsScreen({super.key, this.service});

  /// `eway` or `einvoice` shows that login alone; null both.
  final String? service;

  Future<void> _edit(BuildContext context, WidgetRef ref, PortalLogin l) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _LoginForm(login: l),
    );
    if (saved == true) ref.invalidate(portalLoginsProvider);
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, PortalLogin l) async {
    final ok = await confirmDialog(
      context,
      title: 'Remove this login?',
      message: 'The saved user name and password of the ${l.title} are deleted.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final done = await runWithProgress(
      context,
      () => ref.read(gstPortalRepositoryProvider).removeLogin(l.service).then((_) => true),
      success: 'Removed',
    );
    if (done == true) ref.invalidate(portalLoginsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: CompanyAppBar(
      title: switch (service) {
        'eway' => 'E-way bill login',
        'einvoice' => 'E-invoice login',
        _ => 'E-way bill and e-invoice login',
      },
    ),
    body: AsyncView<List<PortalLogin>>(
      value: ref.watch(portalLoginsProvider),
      onRetry: () => ref.invalidate(portalLoginsProvider),
      builder: (all) {
        final list = [
          for (final l in all)
            if (service == null || l.service == service) l,
        ];
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            CardSection(
              'Logins',
              count: list.length,
              children: [
                for (final l in list)
                  NavRow(
                    icon: l.service == 'eway' ? Icons.local_shipping_outlined : Icons.qr_code_2,
                    color: l.saved ? Accents.green : AristoColors.muted,
                    title: l.title,
                    subtitle: l.saved ? 'User name ${l.username ?? ''}' : 'Not saved yet',
                    trailing: l.saved
                        ? IconButton(
                            tooltip: 'Remove',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _remove(context, ref, l),
                          )
                        : null,
                    onTap: () => _edit(context, ref, l),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                'The password is stored encrypted and never shown again. Today e-way bills and e-invoices go through the '
                'portal files; these logins are for a direct connection later.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AristoColors.muted),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _LoginForm extends ConsumerStatefulWidget {
  const _LoginForm({required this.login});
  final PortalLogin login;
  @override
  ConsumerState<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends ConsumerState<_LoginForm> {
  final _form = GlobalKey<FormState>();
  final _errors = ServerErrors();
  late final _user = TextEditingController(text: widget.login.username ?? '');
  final _password = TextEditingController();

  @override
  void dispose() {
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _errors.clear();
    if (!_form.currentState!.validate()) return;
    try {
      await ref.read(gstPortalRepositoryProvider).saveLogin(widget.login.service, _user.text.trim(), _password.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final m = _errors.apply(e);
      setState(() {});
      showSnack(context, m, error: true);
    }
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
          Text(widget.login.title, style: Theme.of(context).textTheme.titleMedium),
          AppTextField(controller: _user, label: 'User name', required: true, serverError: _errors['username']),
          AppTextField(
            controller: _password,
            label: 'Password',
            required: true,
            obscureText: true,
            serverError: _errors['password'],
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
    ),
  );
}
