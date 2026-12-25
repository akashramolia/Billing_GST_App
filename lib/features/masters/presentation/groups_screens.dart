import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/access.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/search_picker.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../../app/theme.dart';
import '../../history/presentation/history_screen.dart';
import '../../company/presentation/company_screens.dart';
import '../data/master_repositories.dart';
import '../data/models.dart';
import 'pickers.dart';

/// Accounting group tree (APP-GRP-01).
class GroupListScreen extends ConsumerStatefulWidget {
  const GroupListScreen({super.key});
  @override
  ConsumerState<GroupListScreen> createState() => _GroupListScreenState();
}

class _GroupListScreenState extends ConsumerState<GroupListScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final tree = ref.watch(groupTreeProvider);
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Accounting groups'),
      floatingActionButton: !ref.watch(accessProvider).canOpen('/groups/new')
          ? null
          : FloatingActionButton(
              onPressed: () async {
                if (await context.push<bool>('/groups/new') == true) ref.invalidate(groupTreeProvider);
              },
              child: const Icon(Icons.add),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search groups'),
              onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: AsyncView<List<AccountGroup>>(
              value: tree,
              onRetry: () => ref.invalidate(groupTreeProvider),
              builder: (roots) {
                if (_search.isNotEmpty) {
                  final hits = AccountGroup.flatten(roots)
                      .where((e) => e.$1.name.toLowerCase().contains(_search))
                      .toList();
                  return ListView(children: [for (final e in hits) _tile(e.$1, 0)]);
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(groupTreeProvider.future),
                  child: ListView(children: [for (final g in roots) _node(g, 0)]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _node(AccountGroup g, int depth) {
    if (g.children.isEmpty) return _tile(g, depth);
    return ExpansionTile(
      tilePadding: EdgeInsets.only(left: 16.0 + depth * 16, right: 16),
      title: Text(g.name),
      subtitle: Text(g.nature.label),
      leading: Icon(g.isSystem ? Icons.lock_outline : Icons.folder_outlined),
      children: [_tile(g, depth + 1, self: true), for (final c in g.children) _node(c, depth + 1)],
    );
  }

  Widget _tile(AccountGroup g, int depth, {bool self = false}) => ListTile(
    contentPadding: EdgeInsets.only(left: 16.0 + depth * 16, right: 16),
    leading: self ? const Icon(Icons.info_outline) : Icon(g.isSystem ? Icons.lock_outline : Icons.folder_outlined),
    title: Text(self ? 'Open ${g.name}' : g.name),
    subtitle: self ? null : Text(g.nature.label),
    onTap: () => context.push('/groups/${g.id}'),
  );
}

/// Group detail: info, sub-groups and ledgers (APP-GRP-03).
class GroupDetailScreen extends ConsumerWidget {
  const GroupDetailScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tree = ref.watch(groupTreeProvider);
    return AsyncView<List<AccountGroup>>(
      value: tree,
      onRetry: () => ref.invalidate(groupTreeProvider),
      builder: (roots) {
        final g = AccountGroup.flatten(roots).map((e) => e.$1).where((x) => x.id == id).firstOrNull;
        if (g == null) return const Scaffold(body: EmptyView(message: 'Group not found'));
        Future<void> delete() async {
          final ok = await confirmDialog(
            context,
            title: 'Delete group?',
            message: 'Delete "${g.name}"?',
            confirmLabel: 'Delete',
            destructive: true,
          );
          if (!ok || !context.mounted) return;
          final done = await runWithProgress(
            context,
            () => ref.read(groupRepositoryProvider).delete(g.id).then((_) => true),
            success: 'Group deleted',
          );
          if (done == true && context.mounted) {
            ref.invalidate(groupTreeProvider);
            context.pop();
          }
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(g.name),
            actions: [
              if (!g.isSystem && ref.watch(accessProvider).can('ledgers.edit'))
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit),
                  onPressed: () async {
                    if (await context.push<bool>('/groups/${g.id}/edit') == true) ref.invalidate(groupTreeProvider);
                  },
                ),
              PopupMenuButton<String>(
                onSelected: (a) async {
                  if (a == 'history') await openHistory(context, title: g.name, path: '/groups/${g.id}/audit');
                  if (a == 'delete') await delete();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'history', child: Text('History')),
                  if (g.canDelete && ref.watch(accessProvider).can('ledgers.delete'))
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              DetailHeader(
                pill: g.isPrimary ? 'Primary group' : 'Group',
                pillColor: Accents.purple,
                meta: g.nature.label,
                title: g.name,
                lines: [if (g.parentName != null) 'Under ${g.parentName}'],
                badges: [if (g.isSystem) const StatusPill('SYSTEM', color: AristoColors.muted)],
              ),
              InfoSection(
                'Details',
                color: Accents.purple,
                rows: [
                  ('Nature', g.nature.label),
                  ('Under', g.parentName ?? (g.isPrimary ? 'Primary group' : null)),
                  ('Gross profit', g.affectsGrossProfit ? 'Affects gross profit' : null),
                  ('Notes', g.notes),
                  ('Type', g.isSystem ? 'System group (cannot be renamed or deleted)' : null),
                ],
              ),
              CardSection(
                'Sub-groups',
                color: Accents.green,
                trailing: !ref.watch(accessProvider).can('ledgers.create')
                    ? null
                    : TextButton.icon(
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add'),
                        onPressed: () async {
                          if (await context.push<bool>('/groups/new?parent=${g.id}') == true) {
                            ref.invalidate(groupTreeProvider);
                          }
                        },
                      ),
                children: [
                  if (g.children.isEmpty)
                    const NavRow(icon: Icons.account_tree_outlined, title: 'No sub-groups', color: AristoColors.muted),
                  for (final c in g.children)
                    NavRow(
                      icon: Icons.account_tree_outlined,
                      title: c.name,
                      color: Accents.green,
                      onTap: () => context.push('/groups/${c.id}'),
                    ),
                ],
              ),
              CardSection(
                'Ledgers',
                color: AristoColors.orange,
                children: [
                  NavRow(
                    icon: Icons.menu_book_outlined,
                    title: 'View ledgers in this group',
                    color: AristoColors.orange,
                    onTap: () => context.push('/ledgers?group_id=${g.id}&group_name=${Uri.encodeComponent(g.name)}'),
                  ),
                  if (ref.watch(accessProvider).canOpen('/reports/group-summary'))
                    NavRow(
                      icon: Icons.summarize_outlined,
                      title: 'Group summary report',
                      color: Accents.teal,
                      onTap: () => context.push('/reports/group-summary?group_id=${g.id}'),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Create / edit group (APP-GRP-02).
class GroupFormScreen extends ConsumerStatefulWidget {
  const GroupFormScreen({super.key, this.id, this.parentId});
  final int? id;
  final int? parentId;
  @override
  ConsumerState<GroupFormScreen> createState() => _GroupFormScreenState();
}

class _GroupFormScreenState extends ConsumerState<GroupFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _notes = TextEditingController();
  final _errors = ServerErrors();
  AccountGroup? _parent;
  GroupNature _nature = GroupNature.assets;
  bool _affectsGp = false;
  bool _saving = false;
  bool _initialised = false;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _init(List<AccountGroup> roots) {
    if (_initialised) return;
    _initialised = true;
    final flat = AccountGroup.flatten(roots).map((e) => e.$1);
    if (widget.id != null) {
      final g = flat.where((x) => x.id == widget.id).firstOrNull;
      if (g != null) {
        _name.text = g.name;
        _notes.text = g.notes ?? '';
        _nature = g.nature;
        _affectsGp = g.affectsGrossProfit;
        _parent = flat.where((x) => x.id == g.parentId).firstOrNull;
      }
    } else if (widget.parentId != null) {
      _parent = flat.where((x) => x.id == widget.parentId).firstOrNull;
      if (_parent != null) _nature = _parent!.nature;
    }
  }

  Future<void> _save() async {
    _errors.clear();
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final body = {
      'name': _name.text.trim(),
      'parent_id': _parent?.id,
      'nature': _nature.key,
      'affects_gross_profit': _affectsGp,
      'notes': _notes.text.trim(),
    };
    try {
      final repo = ref.read(groupRepositoryProvider);
      widget.id == null ? await repo.create(body) : await repo.update(widget.id!, body);
      if (mounted) {
        showSnack(context, 'Group saved');
        context.pop(true);
      }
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

  @override
  Widget build(BuildContext context) {
    final tree = ref.watch(groupTreeProvider);
    return Scaffold(
      appBar: AppBar(title: Text(widget.id == null ? 'New group' : 'Edit group')),
      body: AsyncView<List<AccountGroup>>(
        value: tree,
        onRetry: () => ref.invalidate(groupTreeProvider),
        builder: (roots) {
          _init(roots);
          final natureEditable = _parent == null;
          final showGp = _nature == GroupNature.income || _nature == GroupNature.expenses;
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppTextField(
                  controller: _name,
                  label: 'Group name',
                  required: true,
                  capitalizeWords: true,
                  serverError: _errors['name'],
                ),
                PickerField<AccountGroup>(
                  label: 'Under group (leave empty for primary)',
                  value: _parent,
                  display: (g) => g.name,
                  pick: (c) => pickGroup(c, ref, excludeId: widget.id),
                  onChanged: (g) => setState(() {
                    _parent = g;
                    if (g != null) {
                      _nature = g.nature;
                      _affectsGp = g.affectsGrossProfit;
                    }
                  }),
                  serverError: _errors['parent_id'],
                ),
                if (_parent != null)
                  TextButton(
                    onPressed: () => setState(() => _parent = null),
                    child: const Text('Make this a primary group'),
                  ),
                AppDropdown<GroupNature>(
                  label: 'Group nature',
                  required: true,
                  value: _nature,
                  items: GroupNature.values,
                  itemLabel: (n) => n.label,
                  onChanged: natureEditable ? (n) => setState(() => _nature = n ?? _nature) : null,
                  serverError: _errors['nature'],
                ),
                if (showGp)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Affects gross profit'),
                    subtitle: const Text('Direct income / expenses'),
                    value: _affectsGp,
                    onChanged: natureEditable ? (v) => setState(() => _affectsGp = v) : null,
                  ),
                AppTextField(controller: _notes, label: 'Notes', maxLines: 3),
                const SizedBox(height: 16),
                FilledButton(onPressed: _saving ? null : _save, child: const Text('Save')),
              ],
            ),
          );
        },
      ),
    );
  }
}
