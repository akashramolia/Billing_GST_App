import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import 'user.dart';

class AuthResult {
  const AuthResult(this.token, this.user);
  final String token;
  final AppUser user;
}

class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  static String get deviceName {
    final name = 'Aristo ${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    return name.length > 60 ? name.substring(0, 60) : name;
  }

  AuthResult _parse(Object? body) {
    final m = body is Map ? body.cast<String, dynamic>() : <String, dynamic>{};
    final data = m['data'] is Map ? (m['data'] as Map).cast<String, dynamic>() : m;
    final token = data.str('token');
    final user = AppUser.fromJson(data.mapOrNull('user') ?? const {});
    return AuthResult(token, user);
  }

  Future<AuthResult> login(String email, String password) async => _parse(
    await _api.post(
      '/auth/login',
      data: {'email': email.trim(), 'password': password, 'device_name': deviceName},
      noAuth: true,
    ),
  );

  Future<AuthResult> register({
    required String name,
    required String businessName,
    required String email,
    required String mobile,
    required String password,
  }) async => _parse(
    await _api.post(
      '/auth/register',
      data: {
        'name': name.trim(),
        'business_name': businessName.trim(),
        'email': email.trim(),
        'mobile': mobile.trim(),
        'password': password,
        'password_confirmation': password,
        'device_name': deviceName,
      },
      noAuth: true,
    ),
  );

  Future<void> forgotPassword(String email) =>
      _api.post('/auth/forgot-password', data: {'email': email.trim()}, noAuth: true);

  Future<AppUser> me() async => AppUser.fromJson(await _api.getData('/auth/me'));

  Future<AppUser> updateProfile(Map<String, dynamic> body) async =>
      AppUser.fromJson(await _api.putData('/auth/me', data: body));

  Future<void> changePassword(String current, String next) => _api.putData(
    '/auth/password',
    data: {'current_password': current, 'password': next, 'password_confirmation': next},
  );

  Future<void> resendVerification() => _api.post('/auth/email/resend');

  Future<void> logout() => _api.post('/auth/logout');

  /// Platform admin → a token for the subscriber's owner user.
  Future<AuthResult> impersonate(int accountId) async =>
      _parse(await _api.post('/admin/accounts/$accountId/impersonate'));

  Future<void> endImpersonation() => _api.post('/auth/impersonation/end');

  Future<void> deleteAccount(String password) => _api.post('/auth/delete-account', data: {'password': password});
}

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository(ref.watch(apiClientProvider)));
