import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';

/// A user the owner added to the account, or the owner (`GET /users`).
class TeamUser {
  const TeamUser({
    required this.id,
    required this.name,
    required this.email,
    this.mobile,
    this.isOwner = false,
    this.isActive = true,
    this.roleId,
    this.roleName,
    this.companies = const [],
  });

  factory TeamUser.fromJson(Map<String, dynamic> j) {
    final role = j.mapOrNull('role');
    return TeamUser(
      id: j.intOf('id'),
      name: j.str('name'),
      email: j.str('email'),
      mobile: j.strOrNull('mobile'),
      isOwner: j.boolOf('is_owner'),
      isActive: j.boolOf('is_active'),
      roleId: role?.intOrNull('id'),
      roleName: role?.strOrNull('name'),
      companies: [for (final c in j.listOfMaps('companies')) (id: c.intOf('id'), name: c.str('name'))],
    );
  }

  final int id;
  final String name;
  final String email;
  final String? mobile;
  final bool isOwner;
  final bool isActive;
  final int? roleId;
  final String? roleName;

  /// Companies the owner assigned to them. Empty for the owner, who opens all.
  final List<({int id, String name})> companies;
}

/// What a role can allow, one row of the role form (`meta.areas` of `GET /roles`).
class PermissionArea {
  const PermissionArea({required this.key, required this.group, required this.label, required this.actions});

  factory PermissionArea.fromJson(Map<String, dynamic> j) => PermissionArea(
    key: j.str('key'),
    group: j.str('group'),
    label: j.str('label'),
    actions: [for (final a in j.listOfMaps('actions')) (a.str('key'), a.str('label'))],
  );

  final String key;
  final String group;
  final String label;

  /// (key, label), e.g. `('create', 'Add')`.
  final List<(String, String)> actions;
}

class TeamRole {
  const TeamRole({required this.id, required this.name, required this.permissions, this.usersCount = 0});

  factory TeamRole.fromJson(Map<String, dynamic> j) => TeamRole(
    id: j.intOf('id'),
    name: j.str('name'),
    usersCount: j.intOf('users_count'),
    permissions: {
      for (final e in (j.mapOrNull('permissions') ?? const <String, dynamic>{}).entries)
        if (e.value is List) e.key: {for (final a in e.value as List) '$a'},
    },
  );

  final int id;
  final String name;
  final int usersCount;
  final Map<String, Set<String>> permissions;

  /// "Receipts: View, Add" lines, in the order of [areas].
  List<String> summary(List<PermissionArea> areas) => [
    for (final a in areas)
      if (permissions[a.key]?.isNotEmpty ?? false)
        a.actions.length == 1 && a.actions.first.$1 == 'use'
            ? a.label
            : '${a.label}: ${[for (final (key, label) in a.actions)
                if (permissions[a.key]!.contains(key)) label].join(', ')}',
  ];
}

typedef TeamRoles = ({List<TeamRole> roles, List<PermissionArea> areas});

/// The owner's users and roles (APP-USR-02, web T-201). Owner only.
class TeamRepository {
  TeamRepository(this._api);
  final ApiClient _api;

  Future<List<TeamUser>> users() async => (await _api.getList('/users')).map(TeamUser.fromJson).toList();

  Future<void> saveUser(int? id, Map<String, dynamic> body) =>
      id == null ? _api.postData('/users', data: body) : _api.putData('/users/$id', data: body);

  Future<void> removeUser(int id) => _api.delete('/users/$id');

  Future<void> sendPasswordLink(int id) => _api.post('/users/$id/password-link');

  Future<TeamRoles> roles() async {
    final body = await _api.get('/roles');
    final meta = body is Map ? body.cast<String, dynamic>().mapOrNull('meta') : null;
    return (
      roles: unwrapList(body).map(TeamRole.fromJson).toList(),
      areas: (meta?.listOfMaps('areas') ?? const []).map(PermissionArea.fromJson).toList(),
    );
  }

  Future<void> saveRole(int? id, String name, Map<String, Set<String>> permissions) {
    final body = {
      'name': name,
      'permissions': {for (final e in permissions.entries) e.key: e.value.toList()},
    };
    return id == null ? _api.postData('/roles', data: body) : _api.putData('/roles/$id', data: body);
  }

  Future<void> deleteRole(int id) => _api.delete('/roles/$id');
}

final teamRepositoryProvider = Provider<TeamRepository>((ref) => TeamRepository(ref.watch(apiClientProvider)));

final teamUsersProvider = FutureProvider.autoDispose<List<TeamUser>>((ref) {
  ref.watch(sessionProvider.select((s) => s.value?.id));
  return ref.watch(teamRepositoryProvider).users();
});

final teamRolesProvider = FutureProvider.autoDispose<TeamRoles>((ref) {
  ref.watch(sessionProvider.select((s) => s.value?.id));
  return ref.watch(teamRepositoryProvider).roles();
});
