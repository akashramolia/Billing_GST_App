import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/auth/access.dart';
import '../../../core/auth/session.dart';
import '../../../core/validators/validators.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/paged_list.dart' show TotalsBar;
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/data/company.dart';
import '../../company/data/company_repository.dart';
import '../data/team.dart';

/// Tools → Users (APP-USR-02): the people who log in to the owner's account, each with a role.
class UsersScreen extends ConsumerWidget {
  const UsersScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [TeamUser? u]) async {
    final data = await runWithProgress(
      context,
      () => (ref.read(teamRolesProvider.future), ref.read(companyRepositoryProvider).list()).wait,
    );
    if (data == null || !context.mounted) return;
    final (roles, companies) = data;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => UserForm(user: u, roles: roles.roles, companies: companies),
    );
    if (saved == true) _reload(ref);
  }

  void _reload(WidgetRef ref) => ref
    ..invalidate(teamUsersProvider)
    ..invalidate(teamRolesProvider)
    // One more or one less user can change whether another may be added.
    ..read(sessionProvider.notifier).refreshUser();

  Future<void> _menu(BuildContext context, WidgetRef ref, TeamUser u, String action) async {
    final repo = ref.read(teamRepositoryProvider);
    if (action == 'edit') return _edit(context, ref, u);
    if (action == 'link') {
      final ok = await confirmDialog(
        context,
        title: 'Send password link?',
        message: 'We will email ${u.email} a link to set a new password.',
        confirmLabel: 'Send',
      );
      if (!ok || !context.mounted) return;
      await runWithProgress(context, () => repo.sendPasswordLink(u.id), success: 'Link sent to ${u.email}');
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'Remove ${u.name}?',
      message:
          'They are logged out and can no longer log in to your account. '
          'Bills and entries they made stay, with their name in History.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final done = await runWithProgress(context, () => repo.removeUser(u.id).then((_) => true), success: 'User removed');
    if (done == true) _reload(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(teamUsersProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Users'),
        actions: [TextButton(onPressed: () => context.push('/settings/roles'), child: const Text('Roles'))],
      ),
      bottomNavigationBar: users.value == null
          ? null
          : TotalsBar(
              count: users.value!.length,
              countLabel: 'users',
              belowFab: ref.watch(accessProvider).has('add_user'),
            ),
      floatingActionButton: !ref.watch(accessProvider).has('add_user')
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(context, ref),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Add user'),
            ),
      body: AsyncView<List<TeamUser>>(
        value: users,
        onRetry: () => ref.invalidate(teamUsersProvider),
        builder: (list) => ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Text(
                'Each person logs in with their own email. They open only the companies you assign, '
                'and their role decides which screens they see and what they may do.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AristoColors.muted),
              ),
            ),
            CardSection(
              'Users',
              count: list.length,
              children: [
                for (final u in list)
                  NavRow(
                    icon: u.isOwner ? Icons.verified_user_outlined : Icons.person_outline,
                    color: !u.isActive ? AristoColors.muted : (u.isOwner ? Accents.green : null),
                    title: u.name,
                    subtitle:
                        '${u.isOwner ? 'Owner' : u.roleName ?? 'No role'}${u.isActive ? '' : ' · Turned off'}\n${u.email}'
                        '\n${u.isOwner ? 'All companies' : (u.companies.isEmpty ? 'No company' : u.companies.map((c) => c.name).join(', '))}',
                    onTap: u.isOwner ? null : () => _edit(context, ref, u),
                    trailing: u.isOwner
                        ? const SizedBox.shrink()
                        : PopupMenuButton<String>(
                            onSelected: (a) => _menu(context, ref, u, a),
                            itemBuilder: (c) => [
                              const PopupMenuItem(value: 'edit', child: Text('Edit')),
                              if (u.isActive) const PopupMenuItem(value: 'link', child: Text('Send password link')),
                              PopupMenuItem(
                                value: 'remove',
                                child: Text('Remove user', style: TextStyle(color: Theme.of(c).colorScheme.error)),
                              ),
                            ],
                          ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Add or edit a user. Pops true once saved.
class UserForm extends ConsumerStatefulWidget {
  const UserForm({super.key, this.user, required this.roles, required this.companies});
  final TeamUser? user;
  final List<TeamRole> roles;

  /// All companies of the account, to tick.
  final List<Company> companies;

  @override
  ConsumerState<UserForm> createState() => _UserFormState();
}

class _UserFormState extends ConsumerState<UserForm> {
  final _form = GlobalKey<FormState>();
  final _errors = ServerErrors();
  late final _name = TextEditingController(text: widget.user?.name);
  late final _email = TextEditingController(text: widget.user?.email);
  late final _mobile = TextEditingController(text: widget.user?.mobile);
  final _password = TextEditingController();
  late TeamRole? _role = widget.roles.where((r) => r.id == widget.user?.roleId).firstOrNull;
  late final Set<int> _companies = {for (final c in widget.user?.companies ?? const []) c.id};
  String? _companyError;
  late bool _active = widget.user?.isActive ?? true;
  bool _busy = false;

  bool get _isNew => widget.user == null;

  @override
  void dispose() {
    for (final c in [_name, _email, _mobile, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    _errors.clear();
    final valid = _form.currentState!.validate();
    setState(
      () => _companyError = _companies.isEmpty && widget.companies.isNotEmpty
          ? 'Choose at least one company for this user.'
          : null,
    );
    if (!valid || _companyError != null) return;
    setState(() => _busy = true);
    final mobile = _mobile.text.trim();
    try {
      await ref.read(teamRepositoryProvider).saveUser(widget.user?.id, {
        'name': _name.text.trim(),
        'mobile': mobile.isEmpty ? null : mobile,
        'account_role_id': _role?.id,
        'company_ids': _companies.toList(),
        if (_isNew) 'email': _email.text.trim(),
        if (_isNew && _password.text.isNotEmpty) 'password': _password.text,
        if (!_isNew) 'is_active': _active,
      });
      if (!mounted) return;
      showSnack(
        context,
        _isNew && _password.text.isEmpty
            ? 'User added. We emailed them a link to set their password.'
            : (_isNew ? 'User added' : 'User saved'),
      );
      Navigator.pop(context, true);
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

  List<Widget> _companyTicks(BuildContext context) {
    final theme = Theme.of(context);
    final all = _companies.length == widget.companies.length;
    final error = _companyError ?? _errors['company_ids'];
    return [
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(child: Text('Companies *', style: theme.textTheme.titleSmall)),
          if (widget.companies.length > 1)
            TextButton(
              onPressed: () => setState(() {
                _companies.clear();
                if (!all) _companies.addAll(widget.companies.map((c) => c.id));
              }),
              child: Text(all ? 'Clear all' : 'Select all'),
            ),
        ],
      ),
      for (final c in widget.companies)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(c.name),
          value: _companies.contains(c.id),
          onChanged: (on) => setState(() {
            on! ? _companies.add(c.id) : _companies.remove(c.id);
            _companyError = null;
          }),
        ),
      Text(
        error ?? 'They can open only the companies ticked here. Tick a company you create later for them too.',
        style: theme.textTheme.bodySmall?.copyWith(color: error != null ? theme.colorScheme.error : AristoColors.muted),
      ),
      const SizedBox(height: 8),
    ];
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
          Text(_isNew ? 'Add user' : widget.user!.email, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          AppTextField(
            controller: _name,
            label: 'Name',
            required: true,
            capitalizeWords: true,
            serverError: _errors['name'],
          ),
          if (_isNew)
            AppTextField(
              controller: _email,
              label: 'Email',
              hint: 'They log in with this email',
              required: true,
              keyboardType: TextInputType.emailAddress,
              validator: Validators.email,
              serverError: _errors['email'],
            ),
          AppDropdown<TeamRole>(
            label: 'Role',
            value: _role,
            required: true,
            items: widget.roles,
            itemLabel: (r) => r.name,
            onChanged: (r) => setState(() => _role = r),
          ),
          if (widget.companies.isNotEmpty) ..._companyTicks(context),
          AppTextField(
            controller: _mobile,
            label: 'Mobile',
            keyboardType: TextInputType.phone,
            maxLength: 10,
            validator: Validators.mobile,
            serverError: _errors['mobile'],
          ),
          if (_isNew) ...[
            AppTextField(
              controller: _password,
              label: 'Password (optional)',
              obscureText: true,
              validator: (v) => v == null || v.isEmpty ? null : Validators.password(v),
              serverError: _errors['password'],
            ),
            Text(
              'Leave the password empty to email them a link to set their own.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AristoColors.muted),
            ),
          ] else
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Can log in'),
              subtitle: const Text('Turn off to log them out everywhere'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _busy ? null : _save, child: Text(_isNew ? 'Add user' : 'Save')),
        ],
      ),
    ),
  );
}
