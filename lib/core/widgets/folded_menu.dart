import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Menu sections the user has closed (APP-MNU-02), as "Tab/Section". Kept on this device; everything starts open.
class FoldedMenu extends AsyncNotifier<Set<String>> {
  static const _prefsKey = 'folded_menu';

  @override
  Future<Set<String>> build() async =>
      ((await SharedPreferences.getInstance()).getStringList(_prefsKey) ?? const []).toSet();

  Future<void> toggle(String section) async {
    final next = {...state.value ?? const <String>{}};
    if (!next.remove(section)) next.add(section);
    state = AsyncData(next);
    await (await SharedPreferences.getInstance()).setStringList(_prefsKey, next.toList());
  }
}

final foldedMenuProvider = AsyncNotifierProvider<FoldedMenu, Set<String>>(FoldedMenu.new);
