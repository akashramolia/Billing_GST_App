import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/auth/session.dart';
import '../features/auth/data/auth_repository.dart';
import 'theme.dart';

/// The selected theme. Aristo by default; saved on the phone and, when the API supports it,
/// on the account (`theme` on `/auth/me`) so the web panel and app match.
class ThemeController extends Notifier<AppThemeKey> {
  static const _prefKey = 'theme';

  @override
  AppThemeKey build() {
    _loadLocal();
    // The account's theme wins once the user is known.
    ref.listen(sessionProvider, (_, next) {
      final fromAccount = AppThemeKey.parse(next.value?.theme);
      if (fromAccount != null && fromAccount != state) {
        state = fromAccount;
        _saveLocal(fromAccount);
      }
    });
    return AppThemeKey.fallback;
  }

  Future<void> _loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = AppThemeKey.parse(prefs.getString(_prefKey));
      if (saved != null && AppThemeKey.parse(ref.read(sessionProvider).value?.theme) == null) state = saved;
    } catch (_) {}
  }

  Future<void> _saveLocal(AppThemeKey t) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, t.key);
    } catch (_) {}
  }

  Future<void> select(AppThemeKey t) async {
    state = t;
    await _saveLocal(t);
    final current = ref.read(sessionProvider).value;
    if (current == null) return;
    try {
      final user = await ref.read(authRepositoryProvider).updateProfile({
        'name': current.name,
        if (current.mobile != null) 'mobile': current.mobile,
        'theme': t.key,
      });
      ref.read(sessionProvider.notifier).setUser(user);
    } catch (_) {
      // Older API without `theme`: the phone keeps the choice.
    }
  }
}

final themeProvider = NotifierProvider<ThemeController, AppThemeKey>(ThemeController.new);
