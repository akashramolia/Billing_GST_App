import 'dart:async';

import 'package:material_ui/material_ui.dart';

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

  /// Optional summary built from the last loaded page (e.g. total count).
  final Widget Function(BuildContext context, int total)? footerBuilder;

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

      body = widget.separated
          ? ListView.separated(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: count,
              separatorBuilder: (_, i) => i < _items.length - 1 ? const Divider(height: 1) : const SizedBox.shrink(),
              itemBuilder: builder,
            )
          : ListView.builder(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: count,
              itemBuilder: builder,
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
        if (widget.footerBuilder != null && _items.isNotEmpty) widget.footerBuilder!(context, _total),
      ],
    );
  }
}
