import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/context/app_context.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';

/// One field that changed in an edit: "Rate: 100.00 → 120.00".
class FieldChange {
  const FieldChange({required this.label, this.from, this.to});
  final String label;
  final String? from;
  final String? to;

  factory FieldChange.fromJson(Map<String, dynamic> j) =>
      FieldChange(label: j.str('label', j.str('field')), from: j.strOrNull('from'), to: j.strOrNull('to'));
}

/// One entry of a record's history (APP-HIS-01): what happened, who did it, when, and what changed.
class HistoryEntry {
  const HistoryEntry({
    required this.event,
    required this.label,
    this.user,
    this.at,
    this.summary,
    this.changes = const [],
  });
  final String event;
  final String label;
  final String? user;
  final DateTime? at;
  final String? summary;
  final List<FieldChange> changes;

  factory HistoryEntry.fromJson(Map<String, dynamic> j) {
    final event = j.str('event', j.str('action'));
    final userValue = j['user'];
    return HistoryEntry(
      event: event,
      label: j.strOrNull('event_label') ?? _labels[event] ?? (event.isEmpty ? 'Change' : event),
      user: userValue is Map ? userValue.cast<String, dynamic>().strOrNull('name') : j.strOrNull('user'),
      at: (j.dateOrNull('at') ?? j.dateOrNull('created_at'))?.toLocal(),
      summary: j.strOrNull('summary'),
      changes: j.listOfMaps('changes').map(FieldChange.fromJson).toList(),
    );
  }

  static const _labels = {'created': 'Created', 'updated': 'Edited', 'cancelled': 'Cancelled', 'deleted': 'Deleted'};
}

/// History of a record by its API path below the company, e.g. `/vouchers/12/history` or `/clients/5/audit`.
final historyProvider = FutureProvider.autoDispose.family<List<HistoryEntry>, String>((ref, path) async {
  final scope = ref.watch(companyScopeProvider);
  final rows = await ref.watch(apiClientProvider).getList(scope.path(path));
  return rows.map(HistoryEntry.fromJson).toList();
});
