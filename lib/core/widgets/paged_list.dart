import 'package:decimal/decimal.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import 'ui.dart';

import '../money/money.dart';
import '../network/paged.dart';
import 'states.dart';

typedef PageFetcher<T> = Future<Paged<T>> Function(ListQuery query);

/// Lets a parent refresh a [PagedListView] (e.g. after saving a record).
class PagedListController extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Searchable, paginated, pull-to-refresh list with empty/error states.
class PagedListView<T> extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    this.controller,
    this.searchHint = 'Search',
    this.showSearch = true,
    this.filters = const {},
    this.emptyMessage = 'Nothing here yet',
    this.emptyAction,
    this.header,
    this.separated = true,
    this.footerBuilder,
    this.totalLabels = const {},
    this.countLabel = 'records',
  });

  final PageFetcher<T> fetch;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final PagedListController? controller;
  final String searchHint;
  final bool showSearch;

  /// Extra query params; changing them reloads the list.
  final Map<String, Object?> filters;
  final String emptyMessage;
  final Widget? emptyAction;
  final Widget? header;
  final bool separated;

  /// Optional custom summary; replaces the default [TotalsBar].
  final Widget Function(BuildContext context, int total, Map<String, dynamic> totals)? footerBuilder;

  /// RULE (Akash, 17 Dec): every list shows a total bar. Keys of `meta.totals` to show, with labels
  /// (e.g. {'amount': 'Total'}); money values are formatted as ₹. Unlisted keys are hidden.
  final Map<String, String> totalLabels;

  /// Word after the record count, e.g. "invoices".
  final String countLabel;

  @override
  State<PagedListView<T>> createState() => _PagedListViewState<T>();
}

class _PagedListViewState<T> extends State<PagedListView<T>> {
  final _items = <T>[];
  final _scroll = ScrollController();
  final _search = TextEditingController();
  Timer? _debounce;
  int _page = 0;
  int _total = 0;
  Map<String, dynamic> _totals = const {};
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_reload);
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _loadMore();
    });
    _reload();
  }

  @override
  void didUpdateWidget(covariant PagedListView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_reload);
      widget.controller?.addListener(_reload);
    }
    if (!_mapEquals(oldWidget.filters, widget.filters)) _reload();
  }

  bool _mapEquals(Map a, Map b) {
    if (a.length != b.length) return false;
    for (final k in a.keys) {
      if (a[k] != b[k]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_reload);
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    _generation++;
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _error = null;
      _loading = false;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    final gen = _generation;
    setState(() => _loading = true);
    try {
      final result = await widget.fetch(ListQuery(page: _page + 1, search: _search.text, filters: widget.filters));
      if (!mounted || gen != _generation) return;
      setState(() {
        _items.addAll(result.items);
        _page = result.currentPage;
        _hasMore = result.hasMore;
        _total = result.total;
        _totals = result.totals;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _reload);
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_items.isEmpty && _error != null) {
      body = ListView(
        children: [
          SizedBox(
            height: 300,
            child: ErrorView(error: _error!, onRetry: _reload),
          ),
        ],
      );
    } else if (_items.isEmpty && _loading) {
      body = const LoadingView();
    } else if (_items.isEmpty) {
      body = ListView(
        children: [
          SizedBox(
            height: 300,
            child: EmptyView(message: widget.emptyMessage, action: widget.emptyAction),
          ),
        ],
      );
    } else {
      final count = _items.length + 1;
      Widget builder(BuildContext c, int i) {
        if (i == _items.length) {
          if (_loading) return const Padding(padding: EdgeInsets.all(16), child: LoadingView());
          if (_error != null) {
            return TextButton(onPressed: _loadMore, child: const Text('Failed to load more. Tap to retry.'));
          }
          return const SizedBox(height: 80);
        }
        return widget.itemBuilder(c, _items[i]);
      }

      // Each row is an outlined card (APP-UI-01), like the report rows; screens that build their
      // own cards pass separated: false.
      body = ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 4),
        itemCount: count,
        itemBuilder: widget.separated
            ? (c, i) => i == _items.length
                  ? builder(c, i)
                  : OutlineCard(
                      padding: EdgeInsets.zero,
                      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                      radius: 12,
                      child: builder(c, i),
                    )
            : builder,
      );
    }

    return Column(
      children: [
        if (widget.showSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              controller: _search,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: widget.searchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          _reload();
                        },
                      ),
              ),
            ),
          ),
        ?widget.header,
        Expanded(
          child: RefreshIndicator(onRefresh: _reload, child: body),
        ),
        if (_items.isNotEmpty)
          widget.footerBuilder?.call(context, _total, _totals) ??
              TotalsBar(count: _total, countLabel: widget.countLabel, totals: _totals, labels: widget.totalLabels),
      ],
    );
  }
}

/// Bottom bar with the record count and the server's totals (whole filtered result).
class TotalsBar extends StatefulWidget {
  const TotalsBar({
    super.key,
    required this.count,
    this.countLabel = 'records',
    this.totals = const {},
    this.labels = const {},
    this.extra = const [],
    this.belowFab = false,
  });

  /// Pre-formatted totals for local lists, e.g. ['Total: ₹ 1,200.00'].
  final List<String> extra;

  /// The bar is the scaffold's bottom bar, so the + button floats above it and never covers it.
  final bool belowFab;
  final int count;
  final String countLabel;
  final Map<String, dynamic> totals;
  final Map<String, String> labels;

  /// Space to keep free on the right of a bar [width] wide (starting at the scaffold's left edge)
  /// for a floating button whose area is [fab], in scaffold coordinates.
  @visibleForTesting
  static double fabInset(Rect? fab, double width) {
    if (fab == null || fab.isEmpty || !width.isFinite || width <= 0) return 0;
    final inset = width - fab.left - 12 + 8;
    return inset.clamp(0, width * 0.7).toDouble();
  }

  @override
  State<TotalsBar> createState() => _TotalsBarState();
}

class _TotalsBarState extends State<TotalsBar> {
  Rect? _fab;

  /// After each frame, look where the screen's + (new) button sits. Reading the scaffold's
  /// geometry after layout (not listening during it) keeps this to one extra frame at most.
  void _checkFab() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final scaffold = Scaffold.maybeOf(context);
      final fab = scaffold != null && scaffold.hasFloatingActionButton
          ? Scaffold.geometryOf(context).value.floatingActionButtonArea
          : null;
      if (fab != _fab) setState(() => _fab = fab);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.belowFab) _checkFab();
    final theme = Theme.of(context);
    final strong = theme.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w800,
      color: theme.brightness == Brightness.dark ? theme.colorScheme.primary : AristoColors.navy,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final parts = <Widget>[
      Text(
        '${widget.count} ${widget.countLabel}',
        style: theme.textTheme.labelLarge?.copyWith(color: AristoColors.muted),
      ),
      for (final e in widget.labels.entries)
        if (widget.totals[e.key] != null) Text('${e.value}: ${_fmtTotal(widget.totals[e.key])}', style: strong),
      for (final x in widget.extra) Text(x, style: strong),
    ];
    // Report-style totals bar (APP-UI-01): white with a top border, navy figures; no filled block.
    // When the screen has a + (new) button, the figures stop short of it so it never covers them
    // (Akash 21 Dec: "Total is not showing, new + button overrides").
    return LayoutBuilder(
      builder: (context, box) {
        final inset = TotalsBar.fabInset(_fab, box.maxWidth);
        return DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(top: BorderSide(color: theme.dividerColor.withValues(alpha: .4))),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 8, 12 + inset, 8),
              child: Wrap(
                alignment: inset > 0 ? WrapAlignment.start : WrapAlignment.spaceBetween,
                spacing: 16,
                runSpacing: 4,
                children: parts,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Formats one total for the bar: money with ₹, `{amount, type}` maps with Dr/Cr.
String _fmtTotal(Object? v) {
  if (v is Map) {
    // {amount, type: Dr/Cr}
    final amt = Decimal.tryParse('${v['amount'] ?? v['balance'] ?? 0}') ?? Decimal.zero;
    final side = v['type'] ?? v['balance_type'];
    return '${formatInr(amt)}${side == null ? '' : ' $side'}';
  }
  final s = '$v';
  if (s.contains('.')) {
    final d = Decimal.tryParse(s);
    if (d != null) return formatInr(d);
  }
  return s;
}
