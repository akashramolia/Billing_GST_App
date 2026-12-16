import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/config/env.dart';
import '../../../core/validators/validators.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../data/auth_repository.dart';

class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/branding/logo_full.png',
                    height: 72,
                    semanticLabel: Env.appName,
                    errorBuilder: (_, _, _) =>
                        Text(Env.appName, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
                  ),
                ),
                const SizedBox(height: 12),
                Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 24),
                child,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key, this.error, this.onRetry});
  final Object? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: error != null ? ErrorView(error: error!, onRetry: onRetry) : const LoadingView(),
  );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _errors = ServerErrors();
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    _errors.clear();
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider.notifier).login(_email.text, _password.text);
    } catch (e) {
      if (mounted) showSnack(context, _errors.apply(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold(
    title: 'Log in to your account',
    child: Form(
      key: _form,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: _email,
              label: 'Email',
              required: true,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              validator: (v) => Validators.email(v, isRequired: true),
              serverError: _errors['email'],
              textInputAction: TextInputAction.next,
            ),
            AppTextField(
              controller: _password,
              label: 'Password',
              required: true,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.password],
              serverError: _errors['password'],
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => context.push('/forgot-password'),
                child: const Text('Forgot password?'),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Log in'),
            ),
            const SizedBox(height: 16),
            TextButton(onPressed: () => context.push('/register'), child: const Text('New here? Create an account')),
          ],
        ),
      ),
    ),
  );
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _business = TextEditingController();
  final _email = TextEditingController();
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _errors = ServerErrors();
  bool _accepted = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _business, _email, _mobile, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    _errors.clear();
    if (!_form.currentState!.validate()) return;
    if (!_accepted) {
      showSnack(context, 'Please accept the Terms and Privacy Policy', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(sessionProvider.notifier)
          .register(
            name: _name.text,
            businessName: _business.text,
            email: _email.text,
            mobile: _mobile.text,
            password: _password.text,
          );
    } catch (e) {
      if (mounted) {
        final msg = _errors.apply(e);
        setState(() {});
        showSnack(context, msg, error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold(
    title: 'Create your account',
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _name,
            label: 'Your name',
            required: true,
            capitalizeWords: true,
            serverError: _errors['name'],
          ),
          AppTextField(
            controller: _business,
            label: 'Business name',
            required: true,
            capitalizeWords: true,
            serverError: _errors['business_name'],
          ),
          AppTextField(
            controller: _email,
            label: 'Email',
            required: true,
            keyboardType: TextInputType.emailAddress,
            validator: (v) => Validators.email(v, isRequired: true),
            serverError: _errors['email'],
          ),
          AppTextField(
            controller: _mobile,
            label: 'Mobile',
            required: true,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            validator: Validators.mobile,
            serverError: _errors['mobile'],
          ),
          AppTextField(
            controller: _password,
            label: 'Password',
            required: true,
            obscureText: true,
            validator: Validators.password,
            serverError: _errors['password'],
          ),
          AppTextField(
            controller: _confirm,
            label: 'Confirm password',
            required: true,
            obscureText: true,
            validator: (v) => v != _password.text ? 'Passwords do not match' : null,
          ),
          CheckboxListTile(
            value: _accepted,
            onChanged: (v) => setState(() => _accepted = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: const Text('I accept the Terms of Service and Privacy Policy'),
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _busy ? null : _submit, child: const Text('Create account')),
          TextButton(onPressed: () => context.pop(), child: const Text('Already have an account? Log in')),
        ],
      ),
    ),
  );
}

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).forgotPassword(_email.text);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold(
    title: 'Reset your password',
    child: _sent
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'If an account exists for this email, we have sent a link to reset the password. Please check your inbox.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => context.pop(), child: const Text('Back to login')),
            ],
          )
        : Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  controller: _email,
                  label: 'Email',
                  required: true,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => Validators.email(v, isRequired: true),
                ),
                const SizedBox(height: 8),
                FilledButton(onPressed: _busy ? null : _submit, child: const Text('Send reset link')),
              ],
            ),
          ),
  );
}
