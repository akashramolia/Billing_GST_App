import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../network/api_client.dart';
import '../network/json.dart';

/// This build's version name (pubspec `version` without `+build`) and platform.
/// Filled in `main()` before the first request.
class AppVersion {
  AppVersion._();
  static String name = '';
  static String get platform => Platform.isIOS ? 'ios' : 'android';

  static Future<void> load() async {
    try {
      name = (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      name = '';
    }
  }

  /// Sent on every API request; the server answers 426 when this version must update.
  static Map<String, String> get headers =>
      name.isEmpty ? const {} : {'X-App-Platform': platform, 'X-App-Version': name};
}

/// Server says this version may no longer be used (APP-UPD-01).
class UpdateRequired {
  const UpdateRequired({this.latestVersion, this.storeUrl, this.message});
  final String? latestVersion;
  final String? storeUrl;
  final String? message;

  factory UpdateRequired.fromJson(Map<String, dynamic> j) => UpdateRequired(
    latestVersion: j.strOrNull('latest_version'),
    storeUrl: j.strOrNull('store_url'),
    message: j.strOrNull('message'),
  );

  static const defaultStoreUrl = 'https://play.google.com/store/apps/details?id=billing.aristo.org';
  String get url => isStoreUrl(storeUrl) ? storeUrl! : defaultStoreUrl;

  /// Only an https link to Google Play or the App Store is opened; anything else falls back to the Play page.
  /// (Security review, Dec 2026.)
  static bool isStoreUrl(String? value) {
    final uri = value == null || value.isEmpty ? null : Uri.tryParse(value);
    return uri != null && uri.scheme == 'https' && (uri.host == 'play.google.com' || uri.host == 'apps.apple.com');
  }
}

/// Null = app may be used. Set by the startup/resume check or by any 426 answer.
class UpdateGate extends Notifier<UpdateRequired?> {
  @override
  UpdateRequired? build() => null;

  void block(UpdateRequired info) => state = info;

  /// `GET /app/version-check` (public). Network errors never block the app.
  Future<void> check() async {
    if (AppVersion.name.isEmpty) return;
    try {
      final data = await ref
          .read(apiClientProvider)
          .getData(
            '/app/version-check',
            query: {'platform': AppVersion.platform, 'version': AppVersion.name},
            noAuth: true,
          );
      state = data.boolOf('update_required') ? UpdateRequired.fromJson(data) : null;
    } catch (_) {
      // Keep the current state; a 426 from the check itself already called block().
    }
  }
}

final updateGateProvider = NotifierProvider<UpdateGate, UpdateRequired?>(UpdateGate.new);
