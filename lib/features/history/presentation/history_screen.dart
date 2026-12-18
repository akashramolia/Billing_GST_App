import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../data/history_entry.dart';

/// Opens the History page of a record from its ⋮ menu (APP-HIS-01, Akash 18 Dec: no History tabs).
Future<void> openHistory(BuildContext context, {required String title, required String path}) => Navigator.of(context)
    .push(
      MaterialPageRoute<void>(
        builder: (_) => HistoryScreen(title: title, path: path),
      ),
    );

/// Who created, edited, cancelled or deleted a record, when, and each field's old → new value.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key, required this.title, required this.path});
  final String title;
  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('History'),
          Text(
            title,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AristoColors.muted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ),
    body: AsyncView<List<HistoryEntry>>(
      value: ref.watch(historyProvider(path)),
      onRetry: () => ref.invalidate(historyProvider(path)),
      builder: (entries) => entries.isEmpty
          ? const EmptyView(message: 'No history yet. Changes made from now on are listed here.')
          : RefreshIndicator(
              onRefresh: () => ref.refresh(historyProvider(path).future),
              child: ListView(
                padding: const EdgeInsets.only(top: 4, bottom: 24),
                children: [
                  SectionTitle('Changes', count: entries.length),
                  for (final e in entries) HistoryCard(entry: e),
                ],
              ),
            ),
    ),
  );
}

class HistoryCard extends StatelessWidget {
  const HistoryCard({super.key, required this.entry});
  final HistoryEntry entry;

  static (IconData, Color) look(String event) => switch (event) {
    'created' => (Icons.add_circle_outline, Accents.green),
    'updated' => (Icons.edit_outlined, Accents.purple),
    'cancelled' => (Icons.block, AristoColors.orange),
    'deleted' => (Icons.delete_outline, Accents.red),
    _ => (Icons.history, Accents.teal),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    final (icon, color) = look(entry.event);
    final at = entry.at;
    final when = at == null ? null : '${displayDate(at)}, ${TimeOfDay.fromDateTime(at).format(context)}';
    final showSummary = entry.summary != null && entry.summary != entry.label && entry.changes.isEmpty;
    return OutlineCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(icon, color: color, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.label,
                      style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700, color: color),
                    ),
                    Text(
                      [if (entry.user != null) 'by ${entry.user}' else 'by System', ?when].join(' · '),
                      style: muted,
                    ),
                  ],
                ),
              ),
              if (entry.changes.isNotEmpty)
                StatusPill('${entry.changes.length} ${entry.changes.length == 1 ? 'CHANGE' : 'CHANGES'}', color: color),
            ],
          ),
          if (showSummary)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(entry.summary!, style: muted),
            ),
          if (entry.changes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Divider(height: 1, color: outlineColor(context)),
            for (final c in entry.changes) _ChangeRow(change: c),
          ],
        ],
      ),
    );
  }
}

class _ChangeRow extends StatelessWidget {
  const _ChangeRow({required this.change});
  final FieldChange change;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final none = Text('—', style: theme.textTheme.bodyMedium?.copyWith(color: AristoColors.muted));
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(change.label, style: theme.textTheme.labelMedium?.copyWith(color: AristoColors.muted)),
          const SizedBox(height: 2),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 2,
            children: [
              if (change.from == null)
                none
              else
                Text(
                  change.from!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Accents.red,
                    decoration: TextDecoration.lineThrough,
                    decorationColor: Accents.red.withValues(alpha: .5),
                  ),
                ),
              const Icon(Icons.arrow_forward, size: 14, color: AristoColors.muted),
              if (change.to == null)
                none
              else
                Text(
                  change.to!,
                  style: theme.textTheme.bodyMedium?.copyWith(color: Accents.green, fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
