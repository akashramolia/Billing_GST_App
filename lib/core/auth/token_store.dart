import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ImageProvider, NetworkImage;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/env.dart';

/// Holds the Sanctum token. Persisted only in secure storage
/// (Keychain / Keystore), cached in memory for request headers.
class TokenStore {
  TokenStore([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
          );

  static const _key = 'auth_token';
  final FlutterSecureStorage _storage;
  String? _cached;
  bool _loaded = false;

  String? get current => _cached;

  Future<String?> read() async {
    if (_loaded) return _cached;
    try {
      _cached = await _storage.read(key: _key);
    } catch (_) {
      _cached = null;
    }
    _loaded = true;
    return _cached;
  }

  Future<void> save(String token) async {
    _cached = token;
    _loaded = true;
    await _storage.write(key: _key, value: token);
  }

  Future<void> clear() async {
    _cached = null;
    _loaded = true;
    try {
      await _storage.delete(key: _key);
      await _storage.delete(key: _adminKey);
    } catch (_) {}
  }

  // While a platform admin impersonates a subscriber, the admin's own token waits here.
  static const _adminKey = 'admin_token';

  Future<void> parkAdminToken(String token) => _storage.write(key: _adminKey, value: token);

  Future<String?> takeAdminToken() async {
    try {
      final t = await _storage.read(key: _adminKey);
      await _storage.delete(key: _adminKey);
      return t;
    } catch (_) {
      return null;
    }
  }

  Future<String?> peekAdminToken() async {
    try {
      return await _storage.read(key: _adminKey);
    } catch (_) {
      return null;
    }
  }
}

final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());

/// Image from an authenticated API URL (e.g. company logo), sent with the Bearer token.
/// The token goes only to the API's own host over https, never to another server (security review, Dec 2026).
ImageProvider authNetworkImage(String url, String? token) =>
    NetworkImage(url, headers: token == null || !sendsTokenTo(url) ? null : {'Authorization': 'Bearer $token'});

/// True when [url] is on the same https host as the API.
bool sendsTokenTo(String url) {
  final target = Uri.tryParse(url);
  final api = Uri.tryParse(Env.apiBaseUrl);
  return target != null && api != null && target.scheme == 'https' && target.host == api.host;
}
