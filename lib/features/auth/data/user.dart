import '../../../core/auth/access.dart';
import '../../../core/network/json.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.businessName,
    this.mobile,
    this.emailVerified = true,
    this.theme,
    this.isPlatformAdmin = false,
    this.impersonatorName,
    this.adminRole,
    this.canImportBankStatements = false,
    this.roleName,
    this.access = Access.full,
  });

  final int id;
  final String name;
  final String email;
  final String? businessName;
  final String? mobile;
  final bool emailVerified;

  /// Theme key saved on the account (shared with the web panel), if the API sends one.
  final String? theme;

  /// SaaS owner (web admin panel). Opens the admin area in the app.
  final bool isPlatformAdmin;

  /// Set while a platform admin is viewing this account (impersonation).
  final String? impersonatorName;
  bool get isImpersonated => impersonatorName != null;

  /// `super` (Akash) or `group` (manages only the subscribers they created). Null for subscribers.
  final String? adminRole;
  bool get isGroupAdmin => isPlatformAdmin && adminRole == 'group';
  bool get isSuperAdmin => isPlatformAdmin && adminRole != 'group';

  /// Main admin or group admin, also while viewing a subscriber (the server decides).
  final bool canImportBankStatements;

  /// Role the owner gave this user; null for the owner (APP-USR-01).
  final String? roleName;
  final Access access;

  factory AppUser.fromJson(Map<String, dynamic> j) {
    return AppUser(
      id: j.intOf('id'),
      name: j.str('name'),
      email: j.str('email'),
      businessName: j.strOrNull('business_name'),
      mobile: j.strOrNull('mobile'),
      emailVerified: j.containsKey('email_verified_at') ? j['email_verified_at'] != null : true,
      theme: j.strOrNull('theme'),
      isPlatformAdmin: j.boolOf('is_platform_admin'),
      impersonatorName: j.mapOrNull('impersonator')?.strOrNull('name'),
      adminRole: j.strOrNull('admin_role'),
      canImportBankStatements: j.boolOf('can_import_bank_statements'),
      roleName: j.mapOrNull('role')?.strOrNull('name'),
      access: _access(j),
    );
  }

  /// A server without roles sends no `permissions`: everyone is the owner there.
  static Access _access(Map<String, dynamic> j) {
    final hidden = {
      if (j['unavailable'] case final List<dynamic> keys)
        for (final k in keys) '$k',
    };
    return !j.containsKey('permissions') || j.boolOf('is_owner')
        ? Access(isOwner: true, hidden: hidden)
        : Access(
            isOwner: false,
            hidden: hidden,
            permissions: {
              for (final e in (j.mapOrNull('permissions') ?? const {}).entries)
                if (e.value is List) e.key: {for (final a in e.value as List) '$a'},
            },
          );
  }
}
