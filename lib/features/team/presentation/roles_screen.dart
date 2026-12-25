import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/paged_list.dart' show TotalsBar;
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../data/team.dart';

/// Tools → Roles (APP-USR-03): what the users of each role may see and do.
class RolesScreen extends ConsumerWidget {
  const RolesScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, List<PermissionArea> areas, [TeamRole? role]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RoleFormScreen(role: role, areas: areas),
      ),
    );
    if (saved == true) ref.invalidate(teamRolesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(teamRolesProvider);
    final loaded = value.value;
    return Scaffold(
      appBar: AppBar(title: const Text('Roles')),
      bottomNavigationBar: loaded == null
          ? null
          : TotalsBar(count: loaded.roles.length, countLabel: 'roles', belowFab: true),
      floatingActionButton: loaded == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(context, ref, loaded.areas),
              icon: const Icon(Icons.add),
              label: const Text('New role'),
            ),
      body: AsyncView<TeamRoles>(
        value: value,
        onRetry: () => ref.invalidate(teamRolesProvider),
        builder: (d) => ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Text(
                'A change works at once for everyone who has the role. '
                'Users, roles, new companies and unlocking stay with the owner.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AristoColors.muted),
              ),
            ),
            for (final r in d.roles) _card(context, ref, r, d.areas),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, WidgetRef ref, TeamRole r, List<PermissionArea> areas) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    final lines = r.summary(areas);
    return OutlineCard(
      onTap: () => _edit(context, ref, areas, r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(r.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              ),
              Text('${r.usersCount} ${r.usersCount == 1 ? 'user' : 'users'}', style: muted),
              const Icon(Icons.chevron_right, color: AristoColors.muted),
            ],
          ),
          const SizedBox(height: 2),
          for (final l in lines.take(3)) Text(l, style: muted),
          if (lines.length > 3) Text('and ${lines.length - 3} more', style: muted),
        ],
      ),
    );
  }
}

/// Add or edit a role: a name and the allowed actions of every area.
class RoleFormScreen extends ConsumerStatefulWidget {
  const RoleFormScreen({super.key, this.role, required this.areas});
  final TeamRole? role;
  final List<PermissionArea> areas;

  @override
  ConsumerState<RoleFormScreen> createState() => _RoleFormScreenState();
}

class _RoleFormScreenState extends ConsumerState<RoleFormScreen> {
  final _form = GlobalKey<FormState>();
  final _errors = ServerErrors();
  late final _name = TextEditingController(text: widget.role?.name);
  late final Map<String, Set<String>> _picked = {
    for (final a in widget.areas) a.key: {...?widget.role?.permissions[a.key]},
  };
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Adding, editing or deleting needs the list, so it brings View along; without View nothing else is left.
  void _toggle(PermissionArea a, String action, bool on) => setState(() {
    final set = _picked[a.key]!;
    if (on) {
      set.add(action);
      if (a.actions.any((x) => x.$1 == 'view')) set.add('view');
    } else {
      set.remove(action);
      if (action == 'view') set.clear();
    }
  });

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      showSnack(context, done);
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

  Future<void> _save() async {
    _errors.clear();
    if (!_form.currentState!.validate()) return;
    await _run(
      () => ref.read(teamRepositoryProvider).saveRole(widget.role?.id, _name.text.trim(), _picked),
      'Role saved',
    );
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(
      context,
      title: 'Delete the role ${widget.role!.name}?',
      message: 'A role that a user still has can\'t be deleted.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (ok) await _run(() => ref.read(teamRepositoryProvider).deleteRole(widget.role!.id), 'Role deleted');
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<PermissionArea>>{};
    for (final a in widget.areas) {
      groups.putIfAbsent(a.group, () => []).add(a);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.role == null ? 'New role' : 'Edit role'),
        actions: [
          if (widget.role != null)
            IconButton(
              tooltip: 'Delete role',
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : _delete,
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: FilledButton(onPressed: _busy ? null : _save, child: const Text('Save')),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: AppTextField(
                controller: _name,
                label: 'Role name',
                hint: 'For example: Shop counter',
                required: true,
                serverError: _errors['name'],
              ),
            ),
            for (final (n, g) in groups.entries.indexed) ...[
              SectionTitle(g.key, color: Accents.at(context, n)),
              for (final a in g.value) _area(a, Accents.at(context, n)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _area(PermissionArea a, Color color) => OutlineCard(
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(a.label, style: const TextStyle(fontWeight: FontWeight.w600)),
        Wrap(
          spacing: 8,
          children: [
            for (final (key, label) in a.actions)
              FilterChip(
                label: Text(label),
                selected: _picked[a.key]!.contains(key),
                // Colour only on the border, text and tick (APP-UI-01).
                selectedColor: Colors.transparent,
                backgroundColor: Colors.transparent,
                checkmarkColor: color,
                side: BorderSide(color: _picked[a.key]!.contains(key) ? color : outlineColor(context)),
                labelStyle: TextStyle(color: _picked[a.key]!.contains(key) ? color : AristoColors.muted),
                onSelected: (on) => _toggle(a, key, on),
              ),
          ],
        ),
      ],
    ),
  );
}
