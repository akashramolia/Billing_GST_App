import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/user.dart';
import '../files/file_service.dart';
import '../network/api_client.dart';
import '../network/app_failure.dart';
import '../context/app_context.dart';
import 'token_store.dart';

/// Logged-in user, or null when signed out.
class SessionController extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() async {
    ref.listen(unauthorizedSignalProvider, (_, _) => _expire());
    ref.listen(roleChangedSignalProvider, (_, _) => refreshUser());
    final token = await ref.read(tokenStoreProvider).read();
    if (token == null) return null;
    try {
      return await ref.read(authRepositoryProvider).me();
    } on UnauthorizedFailure {
      await ref.read(tokenStoreProvider).clear();
      return null;
    }
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> login(String email, String password) async {
    final result = await _repo.login(email, password);
    // Whoever has several companies chooses one after every login (Akash, 25 Dec).
    await AppContextController.clearSaved();
    await ref.read(tokenStoreProvider).save(result.token);
    state = AsyncData(result.user);
    // Reload the full profile in the background.
    refreshUser();
  }

  Future<void> register({
    required String name,
    required String businessName,
    required String email,
    required String mobile,
    required String password,
  }) async {
    final result = await _repo.register(
      name: name,
      businessName: businessName,
      email: email,
      mobile: mobile,
      password: password,
    );
    await ref.read(tokenStoreProvider).save(result.token);
    state = AsyncData(result.user);
  }

  Future<void> refreshUser() async {
    try {
      state = AsyncData(await _repo.me());
    } catch (_) {}
  }

  void setUser(AppUser user) => state = AsyncData(user);

  Future<void> logout() async {
    // While viewing a subscriber, "log out" leaves the subscriber and returns to the admin.
    if (state.value?.isImpersonated ?? false) {
      await endImpersonation();
      return;
    }
    try {
      await _repo.logout();
    } catch (_) {}
    await _wipe();
  }

  /// Platform admin: act as a subscriber. The admin token is parked in secure storage.
  Future<void> impersonate(int accountId) async {
    final tokens = ref.read(tokenStoreProvider);
    final current = state.value;
    if (current == null) return;
    if (current.isImpersonated) {
      // Switching subscriber: end the current one first, back on the admin token.
      await endImpersonation(reload: false);
    }
    final adminToken = tokens.current;
    final AuthResult result;
    try {
      result = await _repo.impersonate(accountId);
    } catch (_) {
      // e.g. 422 suspended: stay (or land back) in the admin area.
      if (current.isImpersonated) state = AsyncData(await _repo.me());
      rethrow;
    }
    if (adminToken != null) await tokens.parkAdminToken(adminToken);
    await AppContextController.clearSaved();
    await tokens.save(result.token);
    state = AsyncData(result.user);
    await refreshUser();
  }

  /// Back to the admin's own session.
  Future<void> endImpersonation({bool reload = true}) async {
    final tokens = ref.read(tokenStoreProvider);
    try {
      await _repo.endImpersonation();
    } catch (_) {}
    final admin = await tokens.takeAdminToken();
    if (admin == null) {
      await _wipe();
      return;
    }
    await tokens.save(admin);
    await AppContextController.clearSaved();
    if (reload) {
      try {
        state = AsyncData(await _repo.me());
      } catch (_) {
        await _wipe();
      }
    }
  }

  Future<void> deleteAccount(String password) async {
    await _repo.deleteAccount(password);
    await _wipe();
  }

  Future<void> _expire() async {
    final user = state.value;
    if (user == null) return;
    // The 2-hour impersonation token ran out: go back to the admin, not to Login.
    if (user.isImpersonated && await ref.read(tokenStoreProvider).peekAdminToken() != null) {
      try {
        await endImpersonation();
        return;
      } catch (_) {}
    }
    await _wipe();
  }

  Future<void> _wipe() async {
    await ref.read(tokenStoreProvider).clear();
    await ref.read(fileServiceProvider).clearTemp();
    state = const AsyncData(null);
  }
}

final sessionProvider = AsyncNotifierProvider<SessionController, AppUser?>(SessionController.new);
