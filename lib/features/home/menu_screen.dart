import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/auth/access.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/ui.dart';
import '../company/presentation/company_screens.dart';
import '../reports/data/report_catalog.dart';
import '../reports/presentation/pinned_reports.dart';
import 'menus.dart';

/// The Menu tab (APP-MNU-03): the nine headings of the web menu. One heading is open at a time, and inside it one
/// sub-heading, so opening one closes the other. The search looks through every screen.
class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key, this.menu = kMenu});
  final List<MenuHeading> menu;

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  static const _opening = Duration(milliseconds: 180);

  final _search = TextEditingController();
  final _keys = <String, GlobalKey>{};

  /// The open heading and the open sub-headings inside it.
  List<String> _path = const [];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle(String title, int depth) {
    final open = _isOpen(title, depth);
    setState(() => _path = [..._path.take(depth), if (!open) title]);
    if (open || depth > 0) return;
    // A heading that closed above this one moves it up; keep it in sight.
    Future<void>.delayed(_opening + const Duration(milliseconds: 40), () {
      final c = _keys[title]?.currentContext;
      if (c != null && c.mounted) {
        Scrollable.ensureVisible(
          c,
          duration: _opening,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
        Scrollable.ensureVisible(
          c,
          duration: _opening,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      }
    });
  }

  bool _isOpen(String title, int depth) => _path.length > depth && _path[depth] == title;

  static List<MenuNode> _allowed(List<MenuNode> nodes, Access access) => [
    for (final n in nodes)
      if (n.route case final r?)
        if (access.canOpen(r)) n else ...const []
      else if (_allowed(n.children, access) case final c when c.isNotEmpty)
        MenuNode.group(n.title, c),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final access = ref.watch(accessProvider);
    final headings = [
      for (final h in widget.menu)
        if (_allowed(h.children, access) case final c when c.isNotEmpty) MenuHeading(h.title, h.icon, h.color, c),
    ];
    final words = _search.text.toLowerCase().trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final hits = [
      if (words.isNotEmpty)
        for (final h in headings)
          for (final (path, node) in menuScreens(h.children, h.title))
            if (words.every('$path ${node.title}'.toLowerCase().contains)) (h, path, node),
    ];
    final pinned = [
      for (final k in ref.watch(pinnedReportsProvider).value ?? const <String>[])
        if (reportByKey(k) case final r? when access.canOpen('/reports/$k')) r,
    ];

    return Scaffold(
      appBar: const CompanyAppBar(title: 'Menu'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search menu',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          if (words.isNotEmpty) ...[
            if (hits.isEmpty) const SizedBox(height: 220, child: EmptyView(message: 'Nothing in the menu matches')),
            for (final (h, path, node) in hits) _hit(theme, h, path, node),
          ] else ...[
            if (pinned.isNotEmpty) _pinned(pinned),
            if (headings.isEmpty)
              const SizedBox(height: 220, child: EmptyView(message: 'Your role has no screens here')),
            for (final h in headings) _heading(theme, h),
          ],
        ],
      ),
    );
  }

  Widget _pinned(List<ReportDef> reports) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final r in reports)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: const Icon(Icons.star, size: 16, color: AristoColors.orange),
                label: Text(r.title),
                onPressed: () => context.push('/reports/${r.key}'),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _hit(ThemeData theme, MenuHeading h, String path, MenuNode node) => OutlineCard(
    margin: const EdgeInsets.only(bottom: 8),
    onTap: () => context.push(node.route!),
    child: Row(
      children: [
        _icon(theme, h, 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(node.title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
              Text(path, style: theme.textTheme.bodySmall?.copyWith(color: AristoColors.muted)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _heading(ThemeData theme, MenuHeading h) {
    final open = _isOpen(h.title, 0);
    final color = _tone(theme, h.color);
    return OutlineCard(
      key: _keys.putIfAbsent(h.title, GlobalKey.new),
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.zero,
      borderColor: open ? color.withValues(alpha: .45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Tap(
            open: open,
            onTap: () => _toggle(h.title, 0),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            children: [
              _icon(theme, h, 38),
              const SizedBox(width: 13),
              Expanded(
                child: Text(
                  h.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: open ? color : null,
                  ),
                ),
              ),
              _arrow(open),
            ],
          ),
          _inside(
            open,
            Container(
              margin: const EdgeInsets.fromLTRB(30, 0, 8, 10),
              padding: const EdgeInsets.only(left: 8),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: color.withValues(alpha: .45), width: 2)),
              ),
              child: _level(theme, h.children, 1, color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _level(ThemeData theme, List<MenuNode> nodes, int depth, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final n in nodes)
        if (n.route case final route?)
          _Tap(
            onTap: () => context.push(route),
            onLongPress: route.startsWith('/reports/') ? () => _pin(route) : null,
            children: [
              _dot(color),
              Expanded(child: Text(n.title, style: theme.textTheme.bodyMedium)),
            ],
          )
        else ...[
          _Tap(
            open: _isOpen(n.title, depth),
            onTap: () => _toggle(n.title, depth),
            children: [
              _dot(color),
              Expanded(
                child: Text(n.title, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              _arrow(_isOpen(n.title, depth)),
            ],
          ),
          _inside(
            _isOpen(n.title, depth),
            Container(
              margin: const EdgeInsets.only(left: 12),
              padding: const EdgeInsets.only(left: 6),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: outlineColor(context))),
              ),
              child: _level(theme, n.children, depth + 1, color),
            ),
          ),
        ],
    ],
  );

  Future<void> _pin(String route) async {
    final def = reportByKey(Uri.parse(route).pathSegments.last);
    if (def == null) return;
    final was = (ref.read(pinnedReportsProvider).value ?? const <String>[]).contains(def.key);
    await ref.read(pinnedReportsProvider.notifier).toggle(def.key);
    if (mounted) showSnack(context, was ? 'Unpinned ${def.title}' : 'Pinned ${def.title} to the top of the menu');
  }

  /// Lighter on black, so the darker colours stay readable.
  static Color _tone(ThemeData theme, Color c) =>
      theme.brightness == Brightness.dark ? Color.lerp(c, Colors.white, .45)! : c;

  static Widget _icon(ThemeData theme, MenuHeading h, double size) {
    final c = _tone(theme, h.color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .3),
        border: Border.all(color: c.withValues(alpha: .35)),
      ),
      child: Icon(h.icon, size: size * .55, color: c),
    );
  }

  static Widget _dot(Color color) => Container(
    width: 7,
    height: 7,
    margin: const EdgeInsets.only(right: 11),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: color.withValues(alpha: .7), width: 1.5),
    ),
  );

  static Widget _arrow(bool open) => AnimatedRotation(
    turns: open ? .25 : 0,
    duration: _opening,
    child: const Icon(Icons.chevron_right, size: 22, color: AristoColors.muted),
  );

  static Widget _inside(bool open, Widget child) => AnimatedSize(
    duration: _opening,
    alignment: Alignment.topCenter,
    curve: Curves.easeOut,
    child: open ? child : const SizedBox(width: double.infinity),
  );
}

/// A menu line to tap, at least 44 high. [open] is set on a heading that opens and closes.
class _Tap extends StatelessWidget {
  const _Tap({
    required this.onTap,
    required this.children,
    this.onLongPress,
    this.open,
    this.padding = const EdgeInsets.fromLTRB(8, 11, 4, 11),
  });
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final List<Widget> children;
  final bool? open;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    expanded: open,
    child: InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: padding,
          child: Row(children: children),
        ),
      ),
    ),
  );
}
