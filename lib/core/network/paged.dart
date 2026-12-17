/// One page of a paginated API list (`{data: [...], meta: {...}}`).
class Paged<T> {
  const Paged({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    required this.perPage,
    this.totals = const {},
  });

  final List<T> items;
  final int currentPage;
  final int lastPage;
  final int total;
  final int perPage;

  /// `meta.totals`: sums over the whole filtered result (not just this page), e.g. {amount: "1234.00"}.
  final Map<String, dynamic> totals;

  bool get hasMore => currentPage < lastPage;

  factory Paged.fromJson(Map<String, dynamic> json, T Function(Map<String, dynamic>) fromJson) {
    final data = (json['data'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => fromJson(e.cast<String, dynamic>()))
        .toList();
    final meta = (json['meta'] as Map?)?.cast<String, dynamic>() ?? const {};
    int asInt(Object? v, int fallback) => v is int ? v : int.tryParse('${v ?? ''}') ?? fallback;
    return Paged(
      items: data,
      currentPage: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
      total: asInt(meta['total'], data.length),
      perPage: asInt(meta['per_page'], data.length),
      totals: (meta['totals'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
  }
}

/// Common list query parameters.
class ListQuery {
  const ListQuery({this.page = 1, this.perPage = 25, this.search, this.filters = const {}});

  final int page;
  final int perPage;
  final String? search;
  final Map<String, Object?> filters;

  Map<String, dynamic> toParams() => {
    'page': page,
    'per_page': perPage,
    if (search != null && search!.trim().isNotEmpty) 'search': search!.trim(),
    for (final e in filters.entries)
      if (e.value != null && '${e.value}'.isNotEmpty) e.key: e.value,
  };

  ListQuery copyWith({int? page, String? search, Map<String, Object?>? filters}) => ListQuery(
    page: page ?? this.page,
    perPage: perPage,
    search: search ?? this.search,
    filters: filters ?? this.filters,
  );
}
