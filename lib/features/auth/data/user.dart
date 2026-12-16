import '../../../core/network/json.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.businessName,
    this.mobile,
    this.emailVerified = true,
    this.planName,
    this.planLimits = const {},
    this.theme,
  });

  final int id;
  final String name;
  final String email;
  final String? businessName;
  final String? mobile;
  final bool emailVerified;
  final String? planName;

  /// Plan limits from the API (e.g. max_companies). Empty = unlimited.
  final Map<String, dynamic> planLimits;

  /// Theme key saved on the account (shared with the web panel), if the API sends one.
  final String? theme;

  factory AppUser.fromJson(Map<String, dynamic> j) {
    final plan = j.mapOrNull('plan');
    return AppUser(
      id: j.intOf('id'),
      name: j.str('name'),
      email: j.str('email'),
      businessName: j.strOrNull('business_name'),
      mobile: j.strOrNull('mobile'),
      emailVerified: j.containsKey('email_verified_at') ? j['email_verified_at'] != null : true,
      planName: plan?.strOrNull('name'),
      planLimits: plan?.mapOrNull('limits') ?? const {},
      theme: j.strOrNull('theme'),
    );
  }
}
