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
  const SectionTitle(this.title, {super.key, this.color, this.count, this.trailing, this.padding});
  final String title;
  final Color? color;
  final int? count;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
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
        ],
      ),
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
