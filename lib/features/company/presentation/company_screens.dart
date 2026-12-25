import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/access.dart';
import '../../../core/auth/session.dart';
import '../../admin/presentation/admin_screens.dart' show showSwitchSubscriber, exitImpersonation;
import '../../../core/auth/token_store.dart';
import '../../../core/context/app_context.dart';
import '../../../core/widgets/ui.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/paged_list.dart' show TotalsBar;
import '../../../core/widgets/states.dart';
import '../data/company.dart';
import '../data/company_repository.dart';

Widget companyAvatar(Company c, {double radius = 20}) => Consumer(
  builder: (context, ref, _) => CircleAvatar(
    radius: radius,
    backgroundImage: c.logoUrl != null ? authNetworkImage(c.logoUrl!, ref.read(tokenStoreProvider).current) : null,
    child: c.logoUrl == null ? Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase()) : null,
  ),
);

/// Shown after login when no company is active (APP-COM-05).
class SelectCompanyScreen extends ConsumerWidget {
  const SelectCompanyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final companies = ref.watch(companiesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select company'),
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).logout(),
          ),
        ],
      ),
      floatingActionButton: !ref.watch(mayCreateCompanyProvider)
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push('/companies/new'),
              icon: const Icon(Icons.add),
              label: const Text('New company'),
            ),
      body: AsyncView<List<Company>>(
        value: companies,
        onRetry: () => ref.invalidate(companiesProvider),
        builder: (list) => list.isEmpty
            ? !(ref.watch(sessionProvider).value?.hasOwnAccount ?? false)
                  ? const EmptyView(
                      message: 'No company is assigned to you yet. Ask the owner of the business.',
                      icon: Icons.business,
                    )
                  : EmptyView(
                      message: 'Welcome! Create your first company to start billing.',
                      icon: Icons.business,
                      action: FilledButton(
                        onPressed: () => context.push('/companies/new'),
                        child: const Text('Create company'),
                      ),
                    )
            : ListView(
                children: [
                  for (final (n, c) in _byBusiness(list).indexed) ...[
                    if (_severalBusinesses(list) && (n == 0 || _byBusiness(list)[n - 1].businessName != c.businessName))
                      SectionTitle(c.businessName ?? ''),
                    ListTile(
                      leading: companyAvatar(c),
                      title: Text(c.name),
                      subtitle: Text(c.gstin ?? c.stateName ?? ''),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await ref.read(appContextProvider.notifier).selectCompany(c);
                        final ctx = ref.read(appContextProvider);
                        if (ctx.hasError && context.mounted) {
                          // e.g. the list was stale: reload it and say why nothing opened.
                          ref.invalidate(companiesProvider);
                          ref.invalidate(appContextProvider);
                          showError(context, ctx.error!);
                        }
                      },
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Companies of several subscribers: show whose each one is (APP-USR-05).
bool _severalBusinesses(List<Company> list) => {for (final c in list) c.businessName}.length > 1;

List<Company> _byBusiness(List<Company> list) => [...list]
  ..sort((a, b) {
    final business = (a.businessName ?? '').compareTo(b.businessName ?? '');
    return business != 0 ? business : a.name.compareTo(b.name);
  });

/// Company master list (APP-COM-02).
class CompanyListScreen extends ConsumerWidget {
  const CompanyListScreen({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref, Company c) async {
    final typed = await promptText(
      context,
      title: 'Delete ${c.name}?',
      message: 'This permanently deletes the company and all its data. Type the company name to confirm.',
      label: 'Company name',
      confirmLabel: 'Delete',
    );
    if (typed == null || !context.mounted) return;
    if (typed.trim() != c.name.trim()) {
      showSnack(context, 'Name does not match', error: true);
      return;
    }
    final ok = await runWithProgress(
      context,
      () => ref.read(companyRepositoryProvider).delete(c.id).then((_) => true),
      success: 'Company deleted',
    );
    if (ok == true) {
      ref.invalidate(companiesProvider);
      ref.read(sessionProvider.notifier).refreshUser();
      if (ref.read(appContextProvider).value?.company?.id == c.id) {
        await AppContextController.clearSaved();
      }
      ref.invalidate(appContextProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final companies = ref.watch(companiesProvider);
    final active = ref.watch(appContextProvider).value?.company?.id;
    final access = ref.watch(accessProvider);
    bool mayEdit(Company c) => (c.access ?? access).can('company.use');
    final several = _severalBusinesses(companies.value ?? const []);
    return Scaffold(
      appBar: AppBar(title: const Text('Companies')),
      bottomNavigationBar: companies.value == null
          ? null
          : TotalsBar(belowFab: true, count: companies.value!.length, countLabel: 'companies'),
      floatingActionButton: !ref.watch(mayCreateCompanyProvider)
          ? null
          : FloatingActionButton(onPressed: () => context.push('/companies/new'), child: const Icon(Icons.add)),
      body: AsyncView<List<Company>>(
        value: companies,
        onRetry: () => ref.invalidate(companiesProvider),
        builder: (list) => RefreshIndicator(
          onRefresh: () => ref.refresh(companiesProvider.future),
          child: ListView(
            children: [
              for (final c in list)
                ListTile(
                  leading: companyAvatar(c),
                  title: Text(c.name),
                  subtitle: Text([if (several) c.businessName, c.gstin, c.stateName].whereType<String>().join(' · ')),
                  trailing: !mayEdit(c) && c.id == active
                      ? null
                      : PopupMenuButton<String>(
                          onSelected: (v) async {
                            switch (v) {
                              case 'switch':
                                await ref.read(appContextProvider.notifier).selectCompany(c);
                                if (context.mounted) context.go('/dashboard');
                              case 'edit':
                                context.push('/companies/${c.id}/edit');
                              case 'delete':
                                _delete(context, ref, c);
                            }
                          },
                          itemBuilder: (_) => [
                            if (c.id != active)
                              const PopupMenuItem(value: 'switch', child: Text('Switch to this company')),
                            if (mayEdit(c)) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                            if (c.canDelete && (c.access ?? access).isOwner)
                              const PopupMenuItem(value: 'delete', child: Text('Delete')),
                          ],
                        ),
                  selected: c.id == active,
                  onTap: mayEdit(c) ? () => context.push('/companies/${c.id}/edit') : null,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet to switch company and financial year (APP-COM-06).
Future<void> showContextSwitcher(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (_) => const _ContextSwitcher(),
);

class _ContextSwitcher extends ConsumerWidget {
  const _ContextSwitcher();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctx = ref.watch(appContextProvider).value;
    final companies = ref.watch(companiesProvider);
    if (ctx == null) return const SizedBox(height: 200, child: LoadingView());
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      child: ListView(
        shrinkWrap: true,
        children: [
          const ListTile(
            title: Text('Financial year', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              const SizedBox(width: 8),
              for (final y in ctx.years)
                ChoiceChip(
                  label: Text('${y.label}${y.isLocked ? ' 🔒' : ''}'),
                  selected: y.id == ctx.fy?.id,
                  onSelected: (_) {
                    ref.read(appContextProvider.notifier).selectFy(y);
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
          const Divider(),
          const ListTile(
            title: Text('Company', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ...companies.when(
            data: (list) => [
              for (final c in list)
                ListTile(
                  leading: companyAvatar(c),
                  title: Text(c.name),
                  subtitle: switch ([
                    if (_severalBusinesses(list)) c.businessName,
                    c.gstin,
                  ].whereType<String>().join(' · ')) {
                    '' => null,
                    final s => Text(s),
                  },
                  trailing: c.id == ctx.company?.id ? const Icon(Icons.check) : null,
                  onTap: () {
                    Navigator.pop(context);
                    if (c.id != ctx.company?.id) {
                      ref.read(appContextProvider.notifier).selectCompany(c);
                      GoRouter.of(context).go('/dashboard');
                    }
                  },
                ),
            ],
            error: (e, _) => [ErrorView(error: e, onRetry: () => ref.invalidate(companiesProvider))],
            loading: () => [const LoadingView()],
          ),
          ListTile(
            leading: const Icon(Icons.business),
            title: const Text('Manage companies'),
            onTap: () {
              Navigator.pop(context);
              GoRouter.of(context).push('/companies');
            },
          ),
        ],
      ),
    );
  }
}

/// App bar showing the screen title plus active company · FY (tap to switch).
class CompanyAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const CompanyAppBar({super.key, required this.title, this.actions, this.bottom});
  final String title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight + 8 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctx = ref.watch(appContextProvider).value;
    final subtitle = ctx?.company == null ? '' : '${ctx!.company!.name} · FY ${ctx.fy?.label ?? '-'}';
    final impersonated = ref.watch(sessionProvider).value?.isImpersonated ?? false;
    return AppBar(
      toolbarHeight: kToolbarHeight + 8,
      bottom: bottom,
      title: InkWell(
        onTap: () => showContextSwitcher(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(subtitle, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall),
                ),
                const Icon(Icons.arrow_drop_down, size: 16),
              ],
            ),
          ],
        ),
      ),
      actions: [
        ...?actions,
        // Platform admin viewing a subscriber: switch to another one from the header (ADM-08).
        if (impersonated)
          IconButton(
            tooltip: 'Switch subscriber',
            icon: const Icon(Icons.switch_account_outlined),
            onPressed: () => showSwitchSubscriber(context, ref),
          ),
        PopupMenuButton<String>(
          tooltip: 'Account',
          icon: const Icon(Icons.account_circle_outlined),
          onSelected: (v) {
            if (v == 'profile') context.push('/settings/profile');
            if (v == 'switch') showSwitchSubscriber(context, ref);
            if (v == 'exit') exitImpersonation(context, ref);
            if (v == 'logout') confirmLogout(context, ref);
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              enabled: false,
              child: Text(ref.read(sessionProvider).value?.email ?? '', overflow: TextOverflow.ellipsis),
            ),
            if (impersonated) ...const [
              PopupMenuItem(
                value: 'switch',
                child: ListTile(leading: Icon(Icons.switch_account_outlined), title: Text('Switch subscriber')),
              ),
              PopupMenuItem(
                value: 'exit',
                child: ListTile(leading: Icon(Icons.admin_panel_settings_outlined), title: Text('Back to admin')),
              ),
            ],
            const PopupMenuItem(
              value: 'profile',
              child: ListTile(leading: Icon(Icons.person_outline), title: Text('Profile & account')),
            ),
            const PopupMenuItem(
              value: 'logout',
              child: ListTile(leading: Icon(Icons.logout), title: Text('Log out')),
            ),
          ],
        ),
      ],
    );
  }
}

/// Asks, then logs out: revokes the token on the server, wipes it from the phone, returns to Login.
Future<void> confirmLogout(BuildContext context, WidgetRef ref) async {
  if (await confirmDialog(
    context,
    title: 'Log out?',
    message: 'You will need to log in again.',
    confirmLabel: 'Log out',
  )) {
    await ref.read(sessionProvider.notifier).logout();
  }
}

/// Re-export for screens that show dates.
String fmtDate(DateTime? d) => displayDate(d);
