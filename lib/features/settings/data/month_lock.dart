import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/context/app_context.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';

/// One month of the working year on the Month lock screen (APP-SET-07).
class MonthRow {
  const MonthRow(this.raw);
  final Map<String, dynamic> raw;

  /// `2026-12`
  String get month => raw.str('month');
  String get label => raw.str('label', month);
  bool get isLocked => raw.boolOf('is_locked');
  String? get lockedBy => raw.strOrNull('locked_by');
  DateTime? get lockedAt => raw.dateOrNull('locked_at')?.toLocal();
  int get salesCount => raw.intOf('sales_count');
  int get vouchersCount => raw.intOf('vouchers_count');
}

/// Months of the year, and whether this person may unlock (the server decides who can).
class MonthLocks {
  const MonthLocks({required this.months, this.canUnlock = false, this.unlockHint});
  final List<MonthRow> months;
  final bool canUnlock;
  final String? unlockHint;

  int get lockedCount => months.where((m) => m.isLocked).length;
  int get salesCount => months.fold(0, (a, m) => a + m.salesCount);
  int get vouchersCount => months.fold(0, (a, m) => a + m.vouchersCount);

  factory MonthLocks.fromJson(Map<String, dynamic> j) {
    final meta = j.mapOrNull('meta') ?? const <String, dynamic>{};
    return MonthLocks(
      months: j.listOfMaps('data').map(MonthRow.new).toList(),
      canUnlock: meta.boolOf('can_unlock'),
      unlockHint: meta.strOrNull('unlock_hint'),
    );
  }
}

class MonthLockRepository {
  MonthLockRepository(this._api, this._scope);
  final ApiClient _api;
  final CompanyScope _scope;

  Future<MonthLocks> list() async {
    final body = await _api.get(_scope.path('/month-locks'), query: {'financial_year_id': _scope.fy.id});
    return MonthLocks.fromJson((body as Map).cast<String, dynamic>());
  }

  Future<void> lock(String month) => _api.post(_scope.path('/month-locks'), data: {'month': month});

  Future<void> unlock(String month) => _api.delete(_scope.path('/month-locks/$month'));
}

final monthLockRepositoryProvider = Provider(
  (ref) => MonthLockRepository(ref.watch(apiClientProvider), ref.watch(companyScopeProvider)),
);

final monthLocksProvider = FutureProvider.autoDispose<MonthLocks>(
  (ref) => ref.watch(monthLockRepositoryProvider).list(),
);
