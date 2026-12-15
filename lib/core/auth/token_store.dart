import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ImageProvider, NetworkImage;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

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
    } catch (_) {}
  }
}

final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());

/// Image from an authenticated API URL (e.g. company logo), sent with the Bearer token.
ImageProvider authNetworkImage(String url, String? token) =>
    NetworkImage(url, headers: token == null ? null : {'Authorization': 'Bearer $token'});
