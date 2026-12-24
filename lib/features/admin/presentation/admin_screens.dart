import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/auth/token_store.dart';
import '../../../core/network/json.dart';
import '../../../core/update/update_gate.dart';
import '../../../core/validators/validators.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../company/presentation/company_screens.dart' show confirmLogout;
import '../../settings/presentation/account_screens.dart' show ChangePasswordScreen;
import '../../settings/presentation/settings_screens.dart' show showThemePicker;
import '../data/admin_repository.dart';

/// Platform admin area (APP-ADM-01..08), same pages as the web admin panel.
final adminRoutes = <RouteBase>[
  StatefulShellRoute.indexedStack(
    builder: (_, _, shell) => AdminShell(shell: shell),
    branches: [
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/admin',
            builder: (_, _) => const AdminDashboardScreen(),
            routes: [GoRoute(path: 'app-versions', builder: (_, _) => const AppVersionsScreen())],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/admin/subscribers',
            builder: (_, _) => const SubscriberListScreen(),
            routes: [
              GoRoute(path: 'new', builder: (_, _) => const AddSubscriberScreen()),
              GoRoute(
                path: ':id',
                builder: (_, s) => SubscriberDetailScreen(id: int.parse(s.pathParameters['id']!)),
              ),
            ],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [GoRoute(path: '/admin/admins', builder: (_, _) => const GroupAdminsScreen())],
      ),
      StatefulShellBranch(
        routes: [GoRoute(path: '/admin/plans', builder: (_, _) => const PlansScreen())],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/admin/account',
            builder: (_, _) => const AdminAccountScreen(),
            routes: [GoRoute(path: 'password', builder: (_, _) => const ChangePasswordScreen())],
          ),
        ],
      ),
    ],
  ),
];

class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  // Branch order in [adminRoutes]: 0 Dashboard, 1 Subscribers, 2 Group admins, 3 Plans, 4 Account.
  static const _all = [
    (Icons.space_dashboard_outlined, Icons.space_dashboard, 'Dashboard'),
    (Icons.groups_outlined, Icons.groups, 'Subscribers'),
    (Icons.supervisor_account_outlined, Icons.supervisor_account, 'Admins'),
    (Icons.workspace_premium_outlined, Icons.workspace_premium, 'Plans'),
    (Icons.manage_accounts_outlined, Icons.manage_accounts, 'Account'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final superAdmin = ref.watch(sessionProvider).value?.isSuperAdmin ?? false;
    // Group admins don't see Group admins / Plans.
    final branches = superAdmin ? const [0, 1, 2, 3, 4] : const [0, 1, 4];
    final selected = branches.indexOf(shell.currentIndex).clamp(0, branches.length - 1);
    void go(int i) => shell.goBranch(branches[i], initialLocation: branches[i] == shell.currentIndex);
    final dests = [for (final b in branches) _all[b]];
    if (MediaQuery.sizeOf(context).width >= 840) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: selected,
              onDestinationSelected: go,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final d in dests)
                  NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: shell),
          ],
        ),
      );
    }
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: go,
        destinations: [
          for (final d in dests) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
        ],
      ),
    );
  }
}

AppBar _adminAppBar(BuildContext context, String title, {List<Widget>? actions}) => AppBar(
  title: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(title),
      Consumer(
        builder: (c, ref, _) => Text(
          (ref.watch(sessionProvider).value?.isGroupAdmin ?? false) ? 'Group admin' : 'Platform admin',
          style: Theme.of(c).textTheme.labelSmall,
        ),
      ),
    ],
  ),
  actions: actions,
);

// ---------------------------------------------------------------- ADM-02

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);
    final superAdmin = ref.watch(sessionProvider).value?.isSuperAdmin ?? false;
    return Scaffold(
      appBar: _adminAppBar(context, 'Dashboard'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/admin/subscribers/new'),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add subscriber'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(adminStatsProvider.future),
        child: AsyncView<List<Map<String, dynamic>>>(
          value: stats,
          onRetry: () => ref.invalidate(adminStatsProvider),
          builder: (tiles) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final t in tiles) _StatTile(label: '${t['label'] ?? t['key']}', value: '${t['value']}'),
                ],
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.groups),
                title: const Text('Subscribers'),
                subtitle: const Text('View, add, suspend or log in as a subscriber'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/admin/subscribers'),
              ),
              if (superAdmin) ...[
                ListTile(
                  leading: const Icon(Icons.supervisor_account),
                  title: const Text('Group admins'),
                  subtitle: const Text('Admins who manage only their own subscribers'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/admin/admins'),
                ),
                ListTile(
                  leading: const Icon(Icons.system_update_outlined),
                  title: const Text('App versions'),
                  subtitle: const Text('Mark a version "update required" to force users to update'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/admin/app-versions'),
                ),
              ],
              ListTile(
                leading: const Icon(Icons.mark_email_unread_outlined),
                title: const Text('Deletion requests'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/admin/subscribers?deletion=1'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final width = w >= 840 ? 220.0 : (w - 44) / 2;
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: cs.outline),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: cs.primary)),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- ADM-03

class SubscriberListScreen extends ConsumerStatefulWidget {
  const SubscriberListScreen({super.key});

  @override
  ConsumerState<SubscriberListScreen> createState() => _SubscriberListScreenState();
}

class _SubscriberListScreenState extends ConsumerState<SubscriberListScreen> {
  final _controller = PagedListController();
  String _filter = 'all';
  bool _initFromQuery = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initFromQuery) {
      _initFromQuery = true;
      if (GoRouterState.of(context).uri.queryParameters['deletion'] == '1') _filter = 'deletion';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Map<String, Object?> get _filters => switch (_filter) {
    'active' => {'status': 'active'},
    'suspended' => {'status': 'suspended'},
    'deletion' => {'deletion_requested': 1},
    _ => const {},
  };

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(adminRepositoryProvider);
    return Scaffold(
      appBar: _adminAppBar(context, 'Subscribers'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.push('/admin/subscribers/new');
          _controller.refresh();
        },
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add subscriber'),
      ),
      body: PagedListView<Subscriber>(
        controller: _controller,
        searchHint: 'Search name, email or mobile',
        filters: _filters,
        fetch: repo.accounts,
        countLabel: 'subscribers',
        totalLabels: const {'companies': 'Companies', 'users': 'Users'},
        emptyMessage: 'No subscribers found',
        header: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              for (final f in const [
                ('all', 'All'),
                ('active', 'Active'),
                ('suspended', 'Suspended'),
                ('deletion', 'Deletion requested'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f.$2),
                    selected: _filter == f.$1,
                    onSelected: (_) => setState(() => _filter = f.$1),
                  ),
                ),
            ],
          ),
        ),
        itemBuilder: (context, s) => ListTile(
          leading: CircleAvatar(child: Text(s.name.isEmpty ? '?' : s.name[0].toUpperCase())),
          title: Text(s.name),
          subtitle: Text(
            [
              s.email,
              if (s.planName != null) s.planName!,
              '${s.companiesCount} companies',
              if (s.adminName != null) 'by ${s.adminName}',
            ].join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: _StatusChip(s),
          onTap: () async {
            await context.push('/admin/subscribers/${s.id}');
            _controller.refresh();
          },
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.s);
  final Subscriber s;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (label, color) = s.deletionRequestedAt != null
        ? ('Deletion req.', cs.error)
        : s.isSuspended
        ? ('Suspended', cs.error)
        : ('Active', Colors.green.shade700);
    return Text(
      label,
      style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
    );
  }
}

class SubscriberDetailScreen extends ConsumerWidget {
  const SubscriberDetailScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(subscriberProvider(id));
    return Scaffold(
      appBar: _adminAppBar(context, value.value?.name ?? 'Subscriber'),
      body: AsyncView<Subscriber>(
        value: value,
        onRetry: () => ref.invalidate(subscriberProvider(id)),
        builder: (s) => RefreshIndicator(
          onRefresh: () {
            ref.invalidate(subscriberMonthLocksProvider(id));
            return ref.refresh(subscriberProvider(id).future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(child: Text(s.name, style: Theme.of(context).textTheme.titleLarge)),
                  _StatusChip(s),
                ],
              ),
              const SizedBox(height: 8),
              InfoRow('Email', s.email),
              InfoRow('Mobile', s.mobile),
              InfoRow('Plan', s.planName),
              InfoRow('Group admin', s.adminName),
              if (ref.watch(sessionProvider).value?.isSuperAdmin ?? false)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.supervisor_account_outlined),
                    label: const Text('Change group admin'),
                    onPressed: () => _assignAdmin(context, ref, s),
                  ),
                ),
              InfoRow('Joined', displayDate(s.createdAt)),
              InfoRow('Companies', '${s.companiesCount}'),
              InfoRow('Users', '${s.usersCount}'),
              InfoRow('Vouchers', s.vouchersCount?.toString()),
              InfoRow('Deletion asked', displayDate(s.deletionRequestedAt)),
              const SizedBox(height: 16),
              // ADM-07
              FilledButton.icon(
                onPressed: s.isSuspended ? null : () => impersonateSubscriber(context, ref, s.id),
                icon: const Icon(Icons.login),
                label: Text('Log in as ${s.name}'),
              ),
              if (s.isSuspended)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text('Reactivate the account to log in as this subscriber.', textAlign: TextAlign.center),
                ),
              const SizedBox(height: 8),
              // ADM-05
              s.isSuspended
                  ? OutlinedButton.icon(
                      onPressed: () => _reactivate(context, ref, s),
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('Reactivate'),
                    )
                  : OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                      onPressed: () => _suspend(context, ref, s),
                      icon: const Icon(Icons.block),
                      label: const Text('Suspend'),
                    ),
              _LockedMonths(accountId: s.id),
              if (s.users.isNotEmpty) ...[
                const SectionHeader('Users'),
                for (final u in s.users)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.person_outline),
                    title: Text('${u['name'] ?? ''}'),
                    subtitle: Text(
                      [
                        '${u['email'] ?? ''}',
                        if (u['email_verified_at'] == null) 'email not verified',
                        if (u['last_login_at'] != null)
                          'last login ${displayDate(DateTime.tryParse('${u['last_login_at']}')?.toLocal())}',
                      ].join(' · '),
                    ),
                  ),
              ],
              if (s.companies.isNotEmpty) ...[
                const SectionHeader('Companies'),
                for (final c in s.companies)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.business_outlined),
                    title: Text('${c['name'] ?? ''}'),
                    subtitle: Text(
                      [
                        if (c['gstin'] != null) '${c['gstin']}',
                        if (c['state_name'] != null) '${c['state_name']}',
                      ].join(' · '),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _assignAdmin(BuildContext context, WidgetRef ref, Subscriber s) async {
    final admins = await runWithProgress(context, () => ref.read(groupAdminsProvider.future));
    if (admins == null || !context.mounted) return;
    final picked = await showModalBottomSheet<(int?,)>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Managed by')),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: const Text('No group admin (super admin only)'),
              onTap: () => Navigator.pop(c, (null,)),
            ),
            for (final a in admins)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(a.name),
                subtitle: Text(a.email),
                trailing: a.name == s.adminName ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(c, (a.id,)),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    await runWithProgress(
      context,
      () => ref.read(adminRepositoryProvider).assignAdmin(s.id, picked.$1),
      success: 'Group admin updated',
    );
    ref.invalidate(subscriberProvider(s.id));
  }

  Future<void> _suspend(BuildContext context, WidgetRef ref, Subscriber s) async {
    final reason = await promptText(
      context,
      title: 'Suspend ${s.name}?',
      label: 'Reason (optional)',
      confirmLabel: 'Suspend',
      required: false,
      message: 'Their users will be logged out and cannot log in until you reactivate the account.',
    );
    if (reason == null || !context.mounted) return;
    await runWithProgress(context, () => ref.read(adminRepositoryProvider).suspend(s.id, reason), success: 'Suspended');
    ref.invalidate(subscriberProvider(s.id));
    ref.invalidate(adminStatsProvider);
  }

  Future<void> _reactivate(BuildContext context, WidgetRef ref, Subscriber s) async {
    if (!await confirmDialog(
      context,
      title: 'Reactivate ${s.name}?',
      message: 'Their users can log in again.',
      confirmLabel: 'Reactivate',
    )) {
      return;
    }
    if (!context.mounted) return;
    await runWithProgress(context, () => ref.read(adminRepositoryProvider).reactivate(s.id), success: 'Reactivated');
    ref.invalidate(subscriberProvider(s.id));
    ref.invalidate(adminStatsProvider);
  }
}

/// Months the subscriber has locked, each with Unlock (APP-ADM-09). Hidden when none is locked.
class _LockedMonths extends ConsumerWidget {
  const _LockedMonths({required this.accountId});
  final int accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locks = ref.watch(subscriberMonthLocksProvider(accountId));
    if (locks.hasError) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Could not load the locked months'),
        trailing: TextButton(
          onPressed: () => ref.invalidate(subscriberMonthLocksProvider(accountId)),
          child: const Text('Retry'),
        ),
      );
    }
    final rows = locks.value ?? const <Map<String, dynamic>>[];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader('Locked months (${rows.length})'),
        for (final l in rows)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.lock_outline),
            title: Text(l.str('label')),
            subtitle: Text(
              [
                l.str('company_name'),
                if (l.strOrNull('locked_by') != null) 'locked by ${l.str('locked_by')}',
              ].join(' · '),
            ),
            trailing: TextButton(onPressed: () => _unlock(context, ref, l), child: const Text('Unlock')),
          ),
      ],
    );
  }

  Future<void> _unlock(BuildContext context, WidgetRef ref, Map<String, dynamic> l) async {
    final ok = await confirmDialog(
      context,
      title: 'Unlock ${l.str('label')}?',
      message: 'Bills and vouchers of ${l.str('company_name')} in this month can be changed again.',
      confirmLabel: 'Unlock',
    );
    if (!ok || !context.mounted) return;
    await runWithProgress(
      context,
      () => ref.read(adminRepositoryProvider).unlockMonth(accountId, l.intOf('id')).then((_) => true),
      success: '${l.str('label')} unlocked',
    );
    ref.invalidate(subscriberMonthLocksProvider(accountId));
  }
}

// ---------------------------------------------------------------- ADM-04

class AddSubscriberScreen extends ConsumerStatefulWidget {
  const AddSubscriberScreen({super.key});

  @override
  ConsumerState<AddSubscriberScreen> createState() => _AddSubscriberScreenState();
}

class _AddSubscriberScreenState extends ConsumerState<AddSubscriberScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _business = TextEditingController();
  final _email = TextEditingController();
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  final _errors = ServerErrors();
  int? _planId;
  int? _adminId;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _business, _email, _mobile, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(_errors.clear);
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final s = await ref.read(adminRepositoryProvider).createAccount({
        'name': _name.text.trim(),
        'business_name': _business.text.trim(),
        'email': _email.text.trim(),
        if (_mobile.text.trim().isNotEmpty) 'mobile': _mobile.text.trim(),
        if (_password.text.isNotEmpty) 'password': _password.text,
        'plan_id': ?_planId,
        'admin_id': ?_adminId,
      });
      ref.invalidate(adminStatsProvider);
      if (!mounted) return;
      showSnack(
        context,
        _password.text.isEmpty ? 'Subscriber added. A set-password email was sent.' : 'Subscriber added',
      );
      context.pushReplacement('/admin/subscribers/${s.id}');
    } catch (e) {
      if (!mounted) return;
      final msg = _errors.apply(e);
      showSnack(context, msg, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final superAdmin = ref.watch(sessionProvider).value?.isSuperAdmin ?? false;
    // Group admins can't pick a plan or owner: the server uses the default plan and the group admin.
    final plans = superAdmin ? (ref.watch(adminPlansProvider).value ?? const <Plan>[]) : const <Plan>[];
    final admins = superAdmin ? (ref.watch(groupAdminsProvider).value ?? const <GroupAdmin>[]) : const <GroupAdmin>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Add subscriber')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppTextField(
              controller: _name,
              label: 'Owner name',
              required: true,
              capitalizeWords: true,
              serverError: _errors['name'],
              validator: (v) => Validators.required(v, 'Owner name'),
            ),
            AppTextField(
              controller: _business,
              label: 'Business name',
              required: true,
              capitalizeWords: true,
              serverError: _errors['business_name'],
              validator: (v) => Validators.required(v, 'Business name'),
            ),
            AppTextField(
              controller: _email,
              label: 'Email',
              required: true,
              keyboardType: TextInputType.emailAddress,
              serverError: _errors['email'],
              validator: (v) => Validators.email(v, isRequired: true),
            ),
            AppTextField(
              controller: _mobile,
              label: 'Mobile',
              keyboardType: TextInputType.phone,
              serverError: _errors['mobile'],
              validator: (v) => (v == null || v.trim().isEmpty) ? null : Validators.mobile(v),
            ),
            AppTextField(
              controller: _password,
              label: 'Password',
              obscureText: true,
              hint: 'Leave blank to email a set-password link',
              serverError: _errors['password'],
              validator: (v) => (v == null || v.isEmpty) ? null : Validators.password(v),
            ),
            if (plans.isNotEmpty)
              AppDropdown<int>(
                label: 'Plan',
                value: _planId ?? plans.where((p) => p.isDefault).firstOrNull?.id,
                items: [for (final p in plans) p.id],
                itemLabel: (id) => plans.firstWhere((p) => p.id == id).name,
                serverError: _errors['plan_id'],
                onChanged: (v) => setState(() => _planId = v),
              ),
            if (admins.isNotEmpty)
              AppDropdown<int>(
                label: 'Group admin (optional)',
                value: _adminId,
                items: [for (final a in admins) a.id],
                itemLabel: (id) => admins.firstWhere((a) => a.id == id).name,
                serverError: _errors['admin_id'],
                onChanged: (v) => setState(() => _adminId = v),
              ),
            const SizedBox(height: 8),
            const Text('The owner\'s email is marked verified. They can log in on the web panel and in the app.'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Add subscriber'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- ADM-06

class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(adminPlansProvider);
    return Scaffold(
      appBar: _adminAppBar(context, 'Plans'),
      bottomNavigationBar: plans.value == null ? null : TotalsBar(count: plans.value!.length, countLabel: 'plans'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref, null),
        icon: const Icon(Icons.add),
        label: const Text('New plan'),
      ),
      body: AsyncView<List<Plan>>(
        value: plans,
        onRetry: () => ref.invalidate(adminPlansProvider),
        builder: (list) => list.isEmpty
            ? const EmptyView(message: 'No plans yet', icon: Icons.workspace_premium_outlined)
            : ListView(
                children: [
                  for (final p in list)
                    ListTile(
                      leading: const Icon(Icons.workspace_premium_outlined),
                      title: Text(p.name + (p.isDefault ? '  (default)' : '') + (p.isActive ? '' : '  (inactive)')),
                      subtitle: Text(
                        [
                          (p.price == null || num.tryParse(p.price!) == 0)
                              ? 'Free'
                              : '₹ ${p.price}${p.interval == 'none' ? '' : ' / ${p.interval}'}',
                          if (p.accountsCount != null) '${p.accountsCount} subscribers',
                          if (p.limits.isEmpty) 'no limits',
                          for (final e in p.limits.entries) '${e.key.replaceAll('_', ' ')}: ${e.value}',
                        ].join(' · '),
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _edit(context, ref, p),
                    ),
                ],
              ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Plan? plan) async {
    final code = TextEditingController(text: plan?.code ?? '');
    final name = TextEditingController(text: plan?.name ?? '');
    final price = TextEditingController(text: plan?.price ?? '0');
    var interval = plan?.interval ?? 'month';
    var isActive = plan?.isActive ?? true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(plan == null ? 'New plan' : 'Edit plan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (plan == null)
                  TextField(
                    controller: code,
                    decoration: const InputDecoration(labelText: 'Code *', hintText: 'e.g. pro'),
                  ),
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Name *'),
                ),
                TextField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Price', prefixText: '₹ '),
                ),
                DropdownButtonFormField<String>(
                  initialValue: interval,
                  decoration: const InputDecoration(labelText: 'Billing interval'),
                  items: const [
                    DropdownMenuItem(value: 'month', child: Text('Per month')),
                    DropdownMenuItem(value: 'year', child: Text('Per year')),
                    DropdownMenuItem(value: 'none', child: Text('One time / free')),
                  ],
                  onChanged: (v) => setState(() => interval = v ?? 'month'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active'),
                  value: isActive,
                  onChanged: (v) => setState(() => isActive = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty || Validators.amount(price.text, isRequired: true) != null) return;
                if (plan == null && code.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final body = {
      if (plan == null) 'code': code.text.trim(),
      'name': name.text.trim(),
      'price': price.text.trim(),
      'interval': interval,
      'is_active': isActive,
    };
    code.dispose();
    name.dispose();
    price.dispose();
    if (saved != true || !context.mounted) return;
    await runWithProgress(
      context,
      () => ref.read(adminRepositoryProvider).savePlan(plan?.id, body),
      success: 'Plan saved',
    );
    ref.invalidate(adminPlansProvider);
  }
}

// ---------------------------------------------------------------- APP-GRP (group admins, super admin only)

class GroupAdminsScreen extends ConsumerStatefulWidget {
  const GroupAdminsScreen({super.key});

  @override
  ConsumerState<GroupAdminsScreen> createState() => _GroupAdminsScreenState();
}

class _GroupAdminsScreenState extends ConsumerState<GroupAdminsScreen> {
  final _controller = PagedListController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _edit(GroupAdmin? a) async {
    final name = TextEditingController(text: a?.name ?? '');
    final email = TextEditingController(text: a?.email ?? '');
    final mobile = TextEditingController(text: a?.mobile ?? '');
    final password = TextEditingController();
    var active = a?.isActive ?? true;
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(a == null ? 'New group admin' : 'Edit group admin'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Name *'),
                    validator: (v) => Validators.required(v, 'Name'),
                  ),
                  TextFormField(
                    controller: email,
                    enabled: a == null,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email *'),
                    validator: (v) => Validators.email(v, isRequired: true),
                  ),
                  TextFormField(
                    controller: mobile,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Mobile'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? null : Validators.mobile(v),
                  ),
                  if (a == null)
                    TextFormField(
                      controller: password,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        helperText: 'Leave blank to email a set-password link',
                      ),
                      validator: (v) => (v == null || v.isEmpty) ? null : Validators.password(v),
                    )
                  else
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active'),
                      subtitle: const Text('Inactive group admins cannot log in'),
                      value: active,
                      onChanged: (v) => setState(() => active = v),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final body = <String, dynamic>{
      'name': name.text.trim(),
      'mobile': mobile.text.trim().isEmpty ? null : mobile.text.trim(),
      if (a == null) 'email': email.text.trim(),
      if (a == null && password.text.isNotEmpty) 'password': password.text,
      if (a != null) 'is_active': active,
    };
    for (final c in [name, email, mobile, password]) {
      c.dispose();
    }
    if (saved != true || !mounted) return;
    final ok = await runWithProgress(
      context,
      () => ref.read(adminRepositoryProvider).saveAdmin(a?.id, body),
      success: a == null
          ? (body.containsKey('password') ? 'Group admin added' : 'Group admin added. A set-password email was sent.')
          : 'Saved',
    );
    if (ok != null) _controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(adminRepositoryProvider);
    return Scaffold(
      appBar: _adminAppBar(context, 'Group admins'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(null),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add group admin'),
      ),
      body: PagedListView<GroupAdmin>(
        controller: _controller,
        fetch: repo.admins,
        searchHint: 'Search name or email',
        countLabel: 'group admins',
        totalLabels: const {'accounts': 'Subscribers'},
        emptyMessage: 'No group admins yet. They can add and manage their own subscribers.',
        itemBuilder: (c, a) => ListTile(
          leading: CircleAvatar(child: Text(a.name.isEmpty ? '?' : a.name[0].toUpperCase())),
          title: Text(a.name),
          subtitle: Text('${a.email} · ${a.accountsCount} subscribers'),
          trailing: a.isActive
              ? null
              : Text(
                  'Inactive',
                  style: TextStyle(color: Theme.of(c).colorScheme.error, fontWeight: FontWeight.w600),
                ),
          onTap: () => _edit(a),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- APP-UPD-03

class AppVersionsScreen extends ConsumerWidget {
  const AppVersionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(appVersionsProvider);
    return Scaffold(
      appBar: _adminAppBar(context, 'App versions'),
      bottomNavigationBar: rows.value == null ? null : TotalsBar(count: rows.value!.length, countLabel: 'versions'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref, null),
        icon: const Icon(Icons.add),
        label: const Text('Add version'),
      ),
      body: AsyncView<List<AppVersionRow>>(
        value: rows,
        onRetry: () => ref.invalidate(appVersionsProvider),
        builder: (list) => ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Users on a version marked "Update required" see only the Update page until they install a newer '
                'version. Versions not listed here are never blocked. This app is version '
                '${AppVersion.name.isEmpty ? '?' : AppVersion.name} (${AppVersion.platform}).',
              ),
            ),
            if (list.isEmpty) const EmptyView(message: 'No versions added yet', icon: Icons.system_update_outlined),
            for (final v in list)
              ListTile(
                leading: Icon(v.platform == 'ios' ? Icons.phone_iphone : Icons.android),
                title: Text('${v.platform == 'ios' ? 'iOS' : 'Android'} ${v.version}${v.isLatest ? '  (latest)' : ''}'),
                subtitle: Text(
                  [
                    if (v.message != null) v.message!,
                    if (v.createdAt != null) 'added ${displayDate(v.createdAt)}',
                  ].join(' · '),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (v.updateRequired)
                      Text(
                        'Update required',
                        style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600),
                      ),
                    PopupMenuButton<String>(
                      onSelected: (a) async {
                        if (a == 'edit') return _edit(context, ref, v);
                        if (a == 'toggle') {
                          await runWithProgress(
                            context,
                            () => ref.read(adminRepositoryProvider).saveAppVersion(v.id, {
                              ...v.raw,
                              'update_required': !v.updateRequired,
                            }),
                            success: v.updateRequired ? 'Unblocked' : 'Marked update required',
                          );
                          ref.invalidate(appVersionsProvider);
                        }
                        if (a == 'delete' && context.mounted) {
                          if (!await confirmDialog(
                            context,
                            title: 'Delete ${v.version}?',
                            message: 'Users on this version will no longer be blocked.',
                            confirmLabel: 'Delete',
                            destructive: true,
                          )) {
                            return;
                          }
                          if (!context.mounted) return;
                          await runWithProgress(
                            context,
                            () => ref.read(adminRepositoryProvider).deleteAppVersion(v.id),
                            success: 'Deleted',
                          );
                          ref.invalidate(appVersionsProvider);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(v.updateRequired ? 'Allow this version' : 'Mark update required'),
                        ),
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        const PopupMenuItem(value: 'delete', child: Text('Delete')),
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

  Future<void> _edit(BuildContext context, WidgetRef ref, AppVersionRow? row) async {
    final version = TextEditingController(text: row?.version ?? '');
    final storeUrl = TextEditingController(text: row?.storeUrl ?? '');
    final message = TextEditingController(text: row?.message ?? '');
    var platform = row?.platform ?? 'android';
    var required = row?.updateRequired ?? true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(row == null ? 'Add version' : 'Edit version'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: platform,
                  decoration: const InputDecoration(labelText: 'Platform'),
                  items: const [
                    DropdownMenuItem(value: 'android', child: Text('Android')),
                    DropdownMenuItem(value: 'ios', child: Text('iOS')),
                  ],
                  onChanged: (v) => setState(() => platform = v ?? 'android'),
                ),
                TextField(
                  controller: version,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Version *', hintText: 'e.g. 0.1.0'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Update required'),
                  subtitle: const Text('Block this version until the user updates'),
                  value: required,
                  onChanged: (v) => setState(() => required = v),
                ),
                TextField(
                  controller: message,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Message for users (optional)'),
                ),
                TextField(
                  controller: storeUrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Store link (optional)',
                    hintText: 'Play Store page by default',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (!RegExp(r'^\d+(\.\d+){0,3}$').hasMatch(version.text.trim())) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final body = {
      'platform': platform,
      'version': version.text.trim(),
      'update_required': required,
      'store_url': storeUrl.text.trim().isEmpty ? null : storeUrl.text.trim(),
      'message': message.text.trim().isEmpty ? null : message.text.trim(),
    };
    version.dispose();
    storeUrl.dispose();
    message.dispose();
    if (saved != true || !context.mounted) return;
    await runWithProgress(
      context,
      () => ref.read(adminRepositoryProvider).saveAppVersion(row?.id, body),
      success: 'Saved',
    );
    ref.invalidate(appVersionsProvider);
  }
}

// ---------------------------------------------------------------- Account

class AdminAccountScreen extends ConsumerWidget {
  const AdminAccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value;
    return Scaffold(
      appBar: _adminAppBar(context, 'Account'),
      body: ListView(
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.admin_panel_settings)),
            title: Text(user?.name ?? ''),
            subtitle: Text('${user?.email ?? ''}\n${(user?.isGroupAdmin ?? false) ? 'Group admin' : 'Super admin'}'),
            isThreeLine: true,
          ),
          const Divider(),
          if (user?.isSuperAdmin ?? false)
            ListTile(
              leading: const Icon(Icons.system_update_outlined),
              title: const Text('App versions'),
              onTap: () => context.go('/admin/app-versions'),
            ),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Theme'),
            onTap: () => showThemePicker(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.password),
            title: const Text('Change password'),
            onTap: () => context.push('/admin/account/password'),
          ),
          ListTile(
            leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
            title: Text('Log out', style: TextStyle(color: Theme.of(context).colorScheme.error)),
            onTap: () => confirmLogout(context, ref),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- ADM-07 / 08

/// Starts (or switches) impersonation. The router then opens the subscriber's books.
Future<void> impersonateSubscriber(BuildContext context, WidgetRef ref, int accountId) async {
  await runWithProgress(context, () => ref.read(sessionProvider.notifier).impersonate(accountId));
}

/// Leaves the subscriber and returns to the admin area.
Future<void> exitImpersonation(BuildContext context, WidgetRef ref) async {
  await runWithProgress(context, () => ref.read(sessionProvider.notifier).endImpersonation());
}

/// Header action while impersonating: pick another subscriber (ADM-08).
Future<void> showSwitchSubscriber(BuildContext context, WidgetRef ref) async {
  final picked = await showModalBottomSheet<Subscriber>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SizedBox(
      height: MediaQuery.sizeOf(ctx).height * 0.8,
      child: Column(
        children: [
          const Padding(padding: EdgeInsets.only(bottom: 4), child: Text('Switch subscriber')),
          Expanded(
            child: PagedListView<Subscriber>(
              searchHint: 'Search subscribers',
              filters: const {'status': 'active'},
              fetch: (q) async {
                // The current token is the subscriber's; /admin needs the parked admin token.
                final admin = await ref.read(tokenStoreProvider).peekAdminToken();
                return ref.read(adminRepositoryProvider).accounts(q, bearer: admin);
              },
              emptyMessage: 'No active subscribers',
              itemBuilder: (c, s) => ListTile(
                leading: CircleAvatar(child: Text(s.name.isEmpty ? '?' : s.name[0].toUpperCase())),
                title: Text(s.name),
                subtitle: Text(s.email),
                onTap: () => Navigator.pop(c, s),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  await impersonateSubscriber(context, ref, picked.id);
}

/// Strip shown on every subscriber screen while the admin is viewing as them (ADM-07).
class ImpersonationBanner extends ConsumerWidget {
  const ImpersonationBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value;
    if (user == null || !user.isImpersonated) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final fg = cs.onTertiaryContainer;
    return Material(
      color: cs.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Icon(Icons.visibility_outlined, size: 18, color: fg),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Viewing as ${user.businessName ?? user.name}',
                style: TextStyle(color: fg, fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(onPressed: () => showSwitchSubscriber(context, ref), child: const Text('Switch')),
            TextButton(onPressed: () => exitImpersonation(context, ref), child: const Text('Exit')),
          ],
        ),
      ),
    );
  }
}
