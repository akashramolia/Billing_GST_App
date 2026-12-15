import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/validators/validators.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../../auth/data/auth_repository.dart';

/// Profile, change password, plan and account deletion (APP-AUTH-06..08).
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
        'business_name': _business.text.trim(),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Profile & account')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            InfoRow('Email', user?.email),
            if (user != null && !user.emailVerified)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.mark_email_unread),
                  title: const Text('Email not verified'),
                  trailing: TextButton(
                    onPressed: () => runWithProgress(
                      context,
                      () => ref.read(authRepositoryProvider).resendVerification(),
                      success: 'Verification email sent',
                    ),
                    child: const Text('Resend'),
                  ),
                ),
              ),
            AppTextField(
              controller: _name,
              label: 'Name',
              required: true,
              capitalizeWords: true,
              serverError: _errors['name'],
            ),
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
            const SizedBox(height: 8),
            FilledButton(onPressed: _saving ? null : _save, child: const Text('Save')),
            const SizedBox(height: 24),
            ListTile(
              leading: const Icon(Icons.workspace_premium),
              title: const Text('Plan'),
              subtitle: Text(user?.planName ?? 'Free'),
            ),
            ListTile(
              leading: const Icon(Icons.password),
              title: const Text('Change password'),
              onTap: () => context.push('/settings/password'),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Log out'),
              onTap: () async {
                if (await confirmDialog(
                  context,
                  title: 'Log out?',
                  message: 'You will need to log in again.',
                  confirmLabel: 'Log out',
                )) {
                  await ref.read(sessionProvider.notifier).logout();
                }
              },
            ),
            const Divider(),
            ListTile(
              leading: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
              title: Text('Delete account', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: _deleteAccount,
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

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  final _errors = ServerErrors();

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
    try {
      await ref.read(authRepositoryProvider).changePassword(_current.text, _next.text);
      if (mounted) {
        showSnack(context, 'Password changed');
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        final m = _errors.apply(e);
        setState(() {});
        showSnack(context, m, error: true);
      }
    }
  }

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
            obscureText: true,
            serverError: _errors['current_password'],
          ),
          AppTextField(
            controller: _next,
            label: 'New password',
            required: true,
            obscureText: true,
            validator: Validators.password,
            serverError: _errors['password'],
          ),
          AppTextField(
            controller: _confirm,
            label: 'Confirm new password',
            required: true,
            obscureText: true,
            validator: (v) => v != _next.text ? 'Passwords do not match' : null,
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: const Text('Change password')),
        ],
      ),
    ),
  );
}
