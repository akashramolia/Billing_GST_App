import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/user.dart';
import '../files/file_service.dart';
import '../network/api_client.dart';
import '../network/app_failure.dart';
import 'token_store.dart';

/// Logged-in user, or null when signed out.
class SessionController extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() async {
    ref.listen(unauthorizedSignalProvider, (_, _) => _expire());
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
    await ref.read(tokenStoreProvider).save(result.token);
    state = AsyncData(result.user);
    // Reload the full profile (plan etc.) in the background.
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
    try {
      await _repo.logout();
    } catch (_) {}
    await _wipe();
  }

  Future<void> deleteAccount(String password) async {
    await _repo.deleteAccount(password);
    await _wipe();
  }

  Future<void> _expire() async {
    if (state.value == null) return;
    await _wipe();
  }

  Future<void> _wipe() async {
    await ref.read(tokenStoreProvider).clear();
    await ref.read(fileServiceProvider).clearTemp();
    state = const AsyncData(null);
  }
}

final sessionProvider = AsyncNotifierProvider<SessionController, AppUser?>(SessionController.new);
