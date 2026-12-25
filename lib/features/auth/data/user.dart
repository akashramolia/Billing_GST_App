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
    this.access = Access.full,
    this.hasOwnAccount = true,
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

  /// What the user may do in their own account, or the first they work for. For the open company use
  /// [accessProvider]: one person can have a role with several subscribers (APP-USR-05).
  final Access access;

  /// Owns a subscriber account. People who only work for others have no business name and no account to delete.
  final bool hasOwnAccount;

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
      access: Access.fromJson(j),
      hasOwnAccount: j['account'] != null || !j.containsKey('permissions'),
    );
  }
}
