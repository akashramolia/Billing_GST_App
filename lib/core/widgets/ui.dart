import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// The look of the Reports menu (APP-RPT-05), shared by every screen (APP-UI-01, Akash 18 Dec):
/// white cards with a thin border, a coloured dot before section titles, colour only on icons,
/// small badges and text. Never a whole box filled with colour.
class Accents {
  Accents._();

  static const Color green = Color(0xFF0E9F6E);
  static const Color purple = Color(0xFF7C3AED);
  static const Color teal = Color(0xFF0E7490);
  static const Color red = Color(0xFFDC2626);

  /// Cycles through accent colours, starting with the theme's primary.
  static Color at(BuildContext context, int i) =>
      [Theme.of(context).colorScheme.primary, green, purple, AristoColors.orange, teal][i % 5];
}

/// Border colour used by outlined cards and tiles.
Color outlineColor(BuildContext context) => Theme.of(context).dividerColor.withValues(alpha: .4);

/// "● Title  3": the section heading of the Reports menu.
class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.title, {
    super.key,
    this.color,
    this.count,
    this.trailing,
    this.padding,
    this.open,
    this.onToggle,
  });
  final String title;
  final Color? color;
  final int? count;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  /// Set together with [onToggle] on a heading that folds its section: shows an arrow, and a tap opens or closes it.
  final bool? open;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color ?? theme.colorScheme.primary, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
          if (count != null) ...[
            const SizedBox(width: 6),
            Text('$count', style: theme.textTheme.labelSmall?.copyWith(color: AristoColors.muted)),
          ],
          const Spacer(),
          ?trailing,
          if (open != null)
            AnimatedRotation(
              turns: open! ? 0.5 : 0,
              duration: const Duration(milliseconds: 150),
              child: const Icon(Icons.expand_more, size: 22, color: AristoColors.muted),
            ),
        ],
      ),
    );
    if (onToggle == null) return row;
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(onTap: onToggle, child: row),
    );
  }
}

/// White card with a thin border (no fill colour), optionally tappable.
class OutlineCard extends StatelessWidget {
  const OutlineCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.fromLTRB(14, 11, 14, 10),
    this.margin = const EdgeInsets.fromLTRB(12, 0, 12, 8),
    this.borderColor,
    this.radius = 14,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor ?? outlineColor(context)),
    );
    return Padding(
      padding: margin,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
  }
}

/// Icon in a lightly tinted circle (the only tint we use).
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, required this.color, this.size = 32});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color.withValues(alpha: .10), shape: BoxShape.circle),
    child: Icon(icon, size: size * .56, color: color),
  );
}

/// Menu tile of the Reports menu: outlined, coloured icon, title (and optional subtitle).
class MenuTile extends StatelessWidget {
  const MenuTile({super.key, required this.title, required this.icon, required this.color, this.subtitle, this.onTap});
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OutlineCard(
      margin: EdgeInsets.zero,
      radius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      onTap: onTap,
      child: Row(
        children: [
          IconBadge(icon, color: color, size: 30),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(color: AristoColors.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lays tiles out 2 / 3 / 4 per row by width, like the Reports menu.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.height = 58});
  final List<Widget> children;
  final double height;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: LayoutBuilder(
      builder: (context, c) {
        final perRow = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 600 ? 3 : 2);
        final w = (c.maxWidth - 8 * (perRow - 1)) / perRow;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final t in children) SizedBox(width: w, height: height, child: t)],
        );
      },
    ),
  );
}

/// Small status pill: tinted text on a faint tint with a thin border.
class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: color.withValues(alpha: .35)),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: .3),
    ),
  );
}

/// "● Title" and an outlined card of label/value rows (detail screens, APP-UI-03).
/// Rows with no value are left out, and the whole section hides when none has one.
class InfoSection extends StatelessWidget {
  const InfoSection(this.title, {super.key, required this.rows, this.color, this.trailing});
  final String title;
  final List<(String, String?)> rows;
  final Color? color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final r in rows)
        if (r.$2 != null && r.$2!.trim().isNotEmpty) r,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final label = theme.textTheme.bodyMedium?.copyWith(color: AristoColors.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title, color: color, trailing: trailing),
        OutlineCard(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(
            children: [
              for (final (label0, value) in shown)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 132, child: Text(label0, style: label)),
                      Expanded(child: Text(value!, style: theme.textTheme.bodyMedium)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "● Title" and an outlined card holding [children] separated by thin lines
/// (settings menus, link lists, form groups).
class CardSection extends StatelessWidget {
  const CardSection(
    this.title, {
    super.key,
    required this.children,
    this.color,
    this.trailing,
    this.padding,
    this.count,
  });
  final String? title;
  final int? count;
  final List<Widget> children;
  final Color? color;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null) SectionTitle(title!, color: color, trailing: trailing, count: count),
      OutlineCard(
        padding: padding ?? EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, c) in children.indexed) ...[
              if (i > 0 && padding == null) Divider(height: 1, color: outlineColor(context)),
              c,
            ],
          ],
        ),
      ),
    ],
  );
}

/// Tappable row with a coloured icon badge, title, optional subtitle and a chevron.
class NavRow extends StatelessWidget {
  const NavRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.color,
    this.onTap,
    this.trailing,
    this.destructive = false,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? color;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = destructive ? Accents.red : (color ?? theme.colorScheme.primary);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            IconBadge(icon, color: c, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: destructive ? Accents.red : null,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(subtitle!, style: theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted)),
                ],
              ),
            ),
            trailing ??
                (onTap == null ? const SizedBox.shrink() : const Icon(Icons.chevron_right, color: AristoColors.muted)),
          ],
        ),
      ),
    );
  }
}

/// Top card of a detail screen: type pill, name, short lines and an optional big figure.
class DetailHeader extends StatelessWidget {
  const DetailHeader({
    super.key,
    required this.pill,
    required this.title,
    this.pillColor,
    this.meta,
    this.lines = const [],
    this.figure,
    this.figureLabel,
    this.figureColor,
    this.badges = const [],
  });
  final String pill;
  final Color? pillColor;
  final String title;

  /// Small text at the right of the pill (e.g. group or code).
  final String? meta;
  final List<String> lines;
  final String? figure;
  final String? figureLabel;
  final Color? figureColor;
  final List<Widget> badges;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final muted = theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    return OutlineCard(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusPill(pill.toUpperCase(), color: pillColor ?? primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(meta ?? '', style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              for (final b in badges) Padding(padding: const EdgeInsets.only(left: 6), child: b),
            ],
          ),
          const SizedBox(height: 10),
          Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          for (final l in lines) Text(l, style: muted),
          if (figure != null) ...[
            const SizedBox(height: 10),
            if (figureLabel != null) Text(figureLabel!, style: muted),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                figure!,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: figureColor ?? (theme.brightness == Brightness.dark ? primary : AristoColors.navy),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The Reports summary card (APP-RPT-05): main figure large, up to three smaller figures under it.
/// Used by every report and by the client/supplier Outstanding and Statement tabs (APP-UI-04).
class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.label, required this.value, this.sub, this.rest = const []});
  final String label;
  final String value;
  final String? sub;

  /// (label, value) pairs shown in a row under the main figure; the first three are used.
  final List<(String, String)> rest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final dark = theme.brightness == Brightness.dark;
    // Dark theme: a dark grey card with a thin brand border instead of the blue gradient (Akash 22 Dec).
    final subColor = dark ? AristoColors.darkMuted : const Color(0xFFC7CCFF);
    final more = rest.take(3).toList();
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: dark ? Border.all(color: primary.withValues(alpha: .35)) : null,
        gradient: LinearGradient(
          colors: dark ? const [AristoColors.darkHigh, AristoColors.darkCard] : [primary, AristoColors.navy],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: subColor, fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (sub != null) Text(sub!, style: TextStyle(color: subColor, fontSize: 11)),
          if (more.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(height: 1, color: Colors.white.withValues(alpha: .18)),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (l, v) in more)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: subColor, fontSize: 10.5),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            v,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One entry as an outlined card, like a report row: title and amount on top, a muted details line,
/// and optional extra widgets (pills, a small balance) under it (APP-UI-04).
class AmountCard extends StatelessWidget {
  const AmountCard({
    super.key,
    required this.title,
    required this.amount,
    this.amountColor,
    this.details = const [],
    this.footer = const [],
    this.onTap,
    this.muted = false,
  });
  final String title;
  final String amount;
  final Color? amountColor;
  final List<String> details;
  final List<Widget> footer;
  final VoidCallback? onTap;

  /// Struck-through look for cancelled entries.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mutedStyle = theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    final navy = theme.brightness == Brightness.dark ? theme.colorScheme.primary : AristoColors.navy;
    final info = details.where((d) => d.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.dividerColor.withValues(alpha: .35)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          decoration: muted ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      amount,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: amountColor ?? navy,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                if (info.isNotEmpty) ...[const SizedBox(height: 3), Text(info, style: mutedStyle)],
                if (footer.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: footer),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
