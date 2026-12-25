import 'package:material_ui/material_ui.dart';

import '../../../core/money/money.dart';
import '../../../core/widgets/fields.dart';
import '../data/voucher.dart';

/// Tick the open challans / proformas that go into one bill (APP-NDC-02).
Future<List<VoucherLink>?> showSourcePicker(BuildContext context, List<Voucher> open) =>
    showModalBottomSheet<List<VoucherLink>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _SourceSheet(open: open),
    );

class _SourceSheet extends StatefulWidget {
  const _SourceSheet({required this.open});
  final List<Voucher> open;
  @override
  State<_SourceSheet> createState() => _SourceSheetState();
}

class _SourceSheetState extends State<_SourceSheet> {
  final _picked = <int>{};

  @override
  Widget build(BuildContext context) {
    final chosen = [
      for (final v in widget.open)
        if (_picked.contains(v.id)) v,
    ];
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Not billed yet', style: Theme.of(context).textTheme.titleMedium),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final v in widget.open)
                  CheckboxListTile(
                    value: _picked.contains(v.id),
                    onChanged: (on) => setState(() => on == true ? _picked.add(v.id!) : _picked.remove(v.id)),
                    title: Text('${v.number ?? ''} · ${v.type.label}'),
                    subtitle: Text(displayDate(v.date)),
                    secondary: Text(formatInr(v.amount)),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Expanded(child: Text('${chosen.length} selected · ${formatInr(sum(chosen.map((v) => v.amount)))}')),
                FilledButton(
                  onPressed: chosen.isEmpty
                      ? null
                      : () => Navigator.pop(context, [
                          for (final v in chosen) VoucherLink(id: v.id!, type: v.type, number: v.number ?? ''),
                        ]),
                  child: const Text('Add to bill'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
