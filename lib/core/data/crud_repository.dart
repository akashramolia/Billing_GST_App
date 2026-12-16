import '../context/app_context.dart';
import '../network/api_client.dart';
import '../network/json.dart';
import '../network/paged.dart';

/// Generic company-scoped REST resource: `/companies/{c}/{resource}`.
class CrudRepository<T> {
  CrudRepository(this.api, this.scope, this.resource, this.fromJson);

  final ApiClient api;
  final CompanyScope scope;
  final String resource;
  final T Function(Map<String, dynamic>) fromJson;

  String get basePath => scope.path('/$resource');

  Future<Paged<T>> list(ListQuery query) async {
    final body = await api.get(basePath, query: query.toParams());
    if (body is List) {
      final items = unwrapList(body).map(fromJson).toList();
      return Paged(items: items, currentPage: 1, lastPage: 1, total: items.length, perPage: items.length);
    }
    return Paged.fromJson(body is Map ? body.cast<String, dynamic>() : {}, fromJson);
  }

  /// Every row, paging through the server's 100-per-page limit.
  Future<List<T>> all({Map<String, Object?> filters = const {}}) async {
    final out = <T>[];
    for (var page = 1; page <= 50; page++) {
      final p = await list(ListQuery(page: page, perPage: 100, filters: filters));
      out.addAll(p.items);
      if (!p.hasMore) break;
    }
    return out;
  }

  Future<T> get(int id) async => fromJson(await api.getData('$basePath/$id'));

  Future<T> create(Map<String, dynamic> body) async => fromJson(await api.postData(basePath, data: body));

  Future<T> update(int id, Map<String, dynamic> body) async => fromJson(await api.putData('$basePath/$id', data: body));

  Future<void> delete(int id) => api.delete('$basePath/$id');
}
