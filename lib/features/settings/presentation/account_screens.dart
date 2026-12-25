import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/access.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/ui.dart';

import '../../company/presentation/company_screens.dart';
import '../../../core/auth/session.dart';
import '../../../core/context/app_context.dart';
import '../../../core/validators/validators.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../../auth/data/auth_repository.dart';

/// Profile, change password and account deletion (APP-AUTH-06..08).
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _business = TextEditingController();
  final _mobile = TextEditingController();
  final _errors = ServerErrors();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final u = ref.read(sessionProvider).value;
    _name.text = u?.name ?? '';
    _business.text = u?.businessName ?? '';
    _mobile.text = u?.mobile ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _business.dispose();
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _errors.clear();
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final user = await ref.read(authRepositoryProvider).updateProfile({
        'name': _name.text.trim(),
        if (ref.read(sessionProvider).value?.hasOwnAccount ?? false) 'business_name': _business.text.trim(),
        'mobile': _mobile.text.trim(),
      });
      ref.read(sessionProvider.notifier).setUser(user);
      if (mounted) showSnack(context, 'Profile updated');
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

  Future<void> _deleteAccount() async {
    final ok = await confirmDialog(
      context,
      title: 'Delete your account?',
      message:
          'Your account and all companies will be scheduled for permanent deletion after 30 days. '
          'You will be logged out on all devices.',
      confirmLabel: 'Continue',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final password = await promptText(
      context,
      title: 'Confirm with password',
      label: 'Password',
      obscure: true,
      confirmLabel: 'Delete account',
    );
    if (password == null || !mounted) return;
    await runWithProgress(
      context,
      () => ref.read(sessionProvider.notifier).deleteAccount(password),
      success: 'Account scheduled for deletion',
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).value;
    final hasOwnAccount = user?.hasOwnAccount ?? false;
    final company = ref.watch(appContextProvider).value?.company;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile & account')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            DetailHeader(
              pill: ref.watch(accessProvider).roleName ?? 'Owner',
              pillColor: Accents.green,
              meta: company == null ? 'Your role' : 'Your role in ${company.name}',
              title: user?.name ?? '',
              lines: [?user?.email],
              badges: [
                if (user != null && !user.emailVerified) const StatusPill('NOT VERIFIED', color: AristoColors.orange),
              ],
            ),
            if (user != null && !user.emailVerified)
              CardSection(
                'Email',
                color: AristoColors.orange,
                children: [
                  NavRow(
                    icon: Icons.mark_email_unread_outlined,
                    color: AristoColors.orange,
                    title: 'Email not verified',
                    subtitle: 'Tap to send the verification email again',
                    onTap: () => runWithProgress(
                      context,
                      () => ref.read(authRepositoryProvider).resendVerification(),
                      success: 'Verification email sent',
                    ),
                  ),
                ],
              ),
            CardSection(
              'Profile',
              color: Accents.purple,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              children: [
                AppTextField(
                  controller: _name,
                  label: 'Name',
                  required: true,
                  capitalizeWords: true,
                  serverError: _errors['name'],
                ),
                if (hasOwnAccount)
                  AppTextField(
                    controller: _business,
                    label: 'Business name',
                    capitalizeWords: true,
                    serverError: _errors['business_name'],
                  ),
                AppTextField(
                  controller: _mobile,
                  label: 'Mobile',
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  validator: Validators.mobile,
                  serverError: _errors['mobile'],
                ),
                const SizedBox(height: 4),
                FilledButton(onPressed: _saving ? null : _save, child: const Text('Save')),
              ],
            ),
            CardSection(
              'Security',
              color: Accents.teal,
              children: [
                NavRow(
                  icon: Icons.password,
                  color: Accents.teal,
                  title: 'Change password',
                  onTap: () => context.push('/settings/password'),
                ),
                NavRow(
                  icon: Icons.logout,
                  color: AristoColors.orange,
                  title: 'Log out',
                  onTap: () => confirmLogout(context, ref),
                ),
              ],
            ),
            if (hasOwnAccount)
              CardSection(
                'Danger zone',
                color: Accents.red,
                children: [
                  NavRow(
                    icon: Icons.delete_forever_outlined,
                    title: 'Delete account',
                    subtitle: 'Removes your account and all companies after 30 days',
                    destructive: true,
                    onTap: _deleteAccount,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

/// Change password (PUT /auth/password). The server signs out every other device and emails the owner.
/// "Forgot current password?" emails a reset link to the signed-in email (POST /auth/forgot-password).
class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  final _errors = ServerErrors();
  bool _show = false;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _errors.clear();
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).changePassword(_current.text, _next.text);
      if (mounted) {
        showSnack(context, 'Password changed. Other devices were logged out.');
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        final m = _errors.apply(e);
        setState(() {});
        showSnack(context, m, error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendResetLink() async {
    final email = ref.read(sessionProvider).value?.email ?? '';
    if (email.isEmpty) return;
    final ok = await confirmDialog(
      context,
      title: 'Forgot current password?',
      message: 'We will email a link to $email. Open it to set a new password.',
      confirmLabel: 'Send link',
    );
    if (!ok || !mounted) return;
    await runWithProgress(
      context,
      () => ref.read(authRepositoryProvider).forgotPassword(email),
      success: 'Reset link sent to $email',
    );
  }

  Widget get _eye => IconButton(
    tooltip: _show ? 'Hide passwords' : 'Show passwords',
    icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
    onPressed: () => setState(() => _show = !_show),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Change password')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppTextField(
            controller: _current,
            label: 'Current password',
            required: true,
            obscureText: !_show,
            suffixIcon: _eye,
            autofillHints: const [AutofillHints.password],
            serverError: _errors['current_password'],
          ),
          AppTextField(
            controller: _next,
            label: 'New password',
            required: true,
            obscureText: !_show,
            suffixIcon: _eye,
            autofillHints: const [AutofillHints.newPassword],
            validator: (v) => v == _current.text && v != null && v.isNotEmpty
                ? 'Must be different from the current password'
                : Validators.password(v),
            serverError: _errors['password'],
          ),
          AppTextField(
            controller: _confirm,
            label: 'Confirm new password',
            required: true,
            obscureText: !_show,
            suffixIcon: _eye,
            validator: (v) => v != _next.text ? 'Passwords do not match' : null,
          ),
          const SizedBox(height: 4),
          Text(
            'Other phones and tablets will be logged out. You will get a confirmation email.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _save, child: const Text('Change password')),
          const SizedBox(height: 8),
          TextButton(onPressed: _busy ? null : _sendResetLink, child: const Text('Forgot current password?')),
        ],
      ),
    ),
  );
}
