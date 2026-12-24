import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../data/final_statement.dart';

/// Tally / Miracle P&L and Balance Sheet (APP-RPT-10).
/// Wide screens with the horizontal layout show the two sides next to each other (the T);
/// phones and the vertical layout show them one under the other.
class FinalStatementView extends StatelessWidget {
  const FinalStatementView({super.key, required this.statement, this.onLedger});
  final FinalStatement statement;
  final void Function(int ledgerId, String name)? onLedger;

  @override
  Widget build(BuildContext context) {
    final st = statement;
    final wide = MediaQuery.sizeOf(context).width >= 700 && st.layout == 'horizontal';
    final muted = Theme.of(context).textTheme.labelMedium?.copyWith(color: AristoColors.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
          child: Text(
            [st.miracle ? 'Amount-first T-format' : 'Standard T-format', st.amountLabel, ?st.scaleLabel].join(' · '),
            style: muted,
          ),
        ),
        for (final s in st.sections)
          Card(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (s.title != null)
                  Container(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: .08),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Text(
                      s.title!,
                      style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary),
                    ),
                  ),
                if (wide)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _side(context, st.leftTitle, s.left, s.leftTotal)),
                        const VerticalDivider(width: 1),
                        Expanded(child: _side(context, st.rightTitle, s.right, s.rightTotal)),
                      ],
                    ),
                  )
                else ...[
                  _side(context, st.leftTitle, s.left, s.leftTotal),
                  const Divider(height: 1),
                  _side(context, st.rightTitle, s.right, s.rightTotal),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _side(BuildContext context, String title, List<StBlock> blocks, String? total) {
    final theme = Theme.of(context);
    final miracle = statement.miracle;
    final rows = statementRows(blocks, miracle: miracle);
    final head = theme.textTheme.labelSmall?.copyWith(
      color: AristoColors.muted,
      fontWeight: FontWeight.w700,
      letterSpacing: .4,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .5),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              if (miracle)
                SizedBox(
                  width: 96,
                  child: Text('AMOUNT', style: head, textAlign: TextAlign.right),
                ),
              if (miracle) const SizedBox(width: 12),
              Expanded(child: Text(title.toUpperCase(), style: head)),
              if (!miracle) Text(statement.amountLabel, style: head),
            ],
          ),
        ),
        for (final r in rows) _row(context, r),
        Container(
          color: AristoColors.totalBar(theme),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              if (miracle) ...[
                SizedBox(width: 96, child: _amt(stAmount(total), Colors.white, bold: true)),
                const SizedBox(width: 12),
                const Expanded(child: SizedBox()),
              ] else ...[
                const Expanded(
                  child: Text(
                    'Total',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
                _amt(stAmount(total), Colors.white, bold: true),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, StRow r) {
    if (r.style == 'blank') return const SizedBox(height: 8);
    final ink = Theme.of(context).colorScheme.onSurface;
    final primary = Theme.of(context).colorScheme.primary;
    final bold = r.style == 'head' || r.style == 'result';
    final link = r.ledgerId != null && onLedger != null;
    final textStyle = TextStyle(
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      fontStyle: r.style == 'sub' || r.style == 'total' ? FontStyle.italic : FontStyle.normal,
      color: link ? primary : (r.style == 'total' ? AristoColors.muted : ink),
    );
    final pct = statement.percent && r.pct != null
        ? Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Text('${r.pct}%', style: const TextStyle(fontSize: 11, color: AristoColors.muted)),
          )
        : null;
    final Widget child;
    if (statement.miracle) {
      child = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Container(
              decoration: r.style == 'total'
                  ? BoxDecoration(
                      border: Border(top: BorderSide(color: ink, width: .8)),
                    )
                  : null,
              child: _amt(stAmount(r.inner), ink, bold: r.style == 'total' || bold),
            ),
          ),
          ?pct,
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: 12.0 * r.indent),
              child: Text(r.text, style: textStyle),
            ),
          ),
        ],
      );
    } else {
      child = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: 12.0 * r.indent),
              child: Text(r.text, style: textStyle),
            ),
          ),
          SizedBox(width: 96, child: _amt(stAmount(r.inner), AristoColors.muted, bold: false)),
          SizedBox(width: 104, child: _amt(stAmount(r.outer), ink, bold: bold)),
          ?pct,
        ],
      );
    }
    return InkWell(
      onTap: link ? () => onLedger!(r.ledgerId!, r.text) : null,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3), child: child),
    );
  }

  static Widget _amt(String text, Color color, {required bool bold}) => Text(
    text,
    textAlign: TextAlign.right,
    style: TextStyle(
      color: color,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}
