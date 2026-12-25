import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pinned reports, shown first on the reports menu (long-press a report, or the star on a report, to pin).
class PinnedReports extends AsyncNotifier<List<String>> {
  static const _prefsKey = 'pinned_reports';

  @override
  Future<List<String>> build() async => (await SharedPreferences.getInstance()).getStringList(_prefsKey) ?? const [];

  Future<void> toggle(String key) async {
    final list = [...(state.value ?? const <String>[])];
    list.contains(key) ? list.remove(key) : list.add(key);
    state = AsyncData(list);
    await (await SharedPreferences.getInstance()).setStringList(_prefsKey, list);
  }
}

final pinnedReportsProvider = AsyncNotifierProvider<PinnedReports, List<String>>(PinnedReports.new);
