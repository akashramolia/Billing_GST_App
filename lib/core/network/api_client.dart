import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/token_store.dart';
import '../config/env.dart';
import 'app_failure.dart';
import 'json.dart';
import '../update/update_gate.dart';

/// Fires when the server answers 401, so the session can be cleared.
class UnauthorizedSignal extends Notifier<int> {
  @override
  int build() => 0;
  void fire() => state++;
}

final unauthorizedSignalProvider = NotifierProvider<UnauthorizedSignal, int>(UnauthorizedSignal.new);

/// Fires when a role does not allow a request: the owner may have changed it since the user was loaded.
class RoleChangedSignal extends Notifier<int> {
  @override
  int build() => 0;
  void fire() => state++;
}

final roleChangedSignalProvider = NotifierProvider<RoleChangedSignal, int>(RoleChangedSignal.new);

/// For files the server works on while we wait: a large XML import or export.
const kLongRequest = Duration(minutes: 4);

final dioProvider = Provider<Dio>((ref) {
  final tokens = ref.watch(tokenStoreProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 60),
      headers: {'Accept': 'application/json'},
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        options.headers.addAll(AppVersion.headers);
        // `bearer` lets a platform admin call /admin while viewing a subscriber.
        final token = options.extra['bearer'] as String? ?? tokens.current;
        if (token != null && options.extra['noAuth'] != true) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        // Shared hosting returns an occasional 5xx under bursts: retry a GET once.
        final opts = error.requestOptions;
        final status = error.response?.statusCode ?? 0;
        if (opts.method == 'GET' && status >= 500 && status <= 504 && opts.extra['retried'] != true) {
          opts.extra['retried'] = true;
          await Future<void>.delayed(const Duration(seconds: 1));
          try {
            return handler.resolve(await dio.fetch<dynamic>(opts));
          } on DioException catch (e) {
            return handler.next(e);
          }
        }
        if (status == 426) {
          final body = error.response?.data;
          final data = body is Map ? (body['data'] is Map ? body['data'] as Map : body) : const {};
          ref.read(updateGateProvider.notifier).block(UpdateRequired.fromJson(data.cast<String, dynamic>()));
        }
        if (error.response?.statusCode == 401 &&
            error.requestOptions.extra['noAuth'] != true &&
            error.requestOptions.extra['bearer'] == null) {
          ref.read(unauthorizedSignalProvider.notifier).fire();
        }
        final code = error.response?.data is Map ? (error.response!.data as Map)['code'] : null;
        if (status == 403 && const {'ROLE_FORBIDDEN', 'COMPANY_NOT_ASSIGNED', 'NOT_AVAILABLE'}.contains(code)) {
          ref.read(roleChangedSignalProvider.notifier).fire();
        }
        handler.next(error);
      },
    ),
  );
  if (kDebugMode) {
    dio.interceptors.add(_RedactingLogInterceptor());
  }
  return dio;
});

/// Debug-only logger that never prints tokens, passwords or bodies.
class _RedactingLogInterceptor extends Interceptor {
  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    debugPrint('[api] ${response.requestOptions.method} ${response.requestOptions.path} → ${response.statusCode}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    debugPrint(
      '[api] ${err.requestOptions.method} ${err.requestOptions.path} ✗ ${err.response?.statusCode ?? err.type.name}',
    );
    handler.next(err);
  }
}

/// Thin wrapper over Dio that maps every error to [AppFailure].
class ApiClient {
  ApiClient(this._dio);
  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw mapError(e);
    }
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query, String? bearer, bool noAuth = false}) => _guard(
    () async => (await _dio.get<dynamic>(
      path,
      queryParameters: _clean(query),
      options: Options(extra: {'bearer': ?bearer, 'noAuth': noAuth}),
    )).data,
  );

  Future<Map<String, dynamic>> getData(String path, {Map<String, dynamic>? query, bool noAuth = false}) async =>
      unwrapData(await get(path, query: query, noAuth: noAuth));

  Future<List<Map<String, dynamic>>> getList(String path, {Map<String, dynamic>? query}) async =>
      unwrapList(await get(path, query: query));

  Future<dynamic> post(String path, {Object? data, bool noAuth = false, String? bearer}) => _guard(
    () async => (await _dio.post<dynamic>(
      path,
      data: data,
      options: Options(extra: {'noAuth': noAuth, 'bearer': ?bearer}),
    )).data,
  );

  Future<Map<String, dynamic>> postData(String path, {Object? data, bool noAuth = false}) async =>
      unwrapData(await post(path, data: data, noAuth: noAuth));

  /// [postData] for work that takes the server longer than usual.
  Future<Map<String, dynamic>> postLong(String path, {Object? data}) => _guard(
    () async => unwrapData(
      (await _dio.post<dynamic>(
        path,
        data: data,
        options: Options(receiveTimeout: kLongRequest),
      )).data,
    ),
  );

  Future<Map<String, dynamic>> putData(String path, {Object? data}) =>
      _guard(() async => unwrapData((await _dio.put<dynamic>(path, data: data)).data));

  /// Like [putData], with `meta` too.
  Future<Map<String, dynamic>> put(String path, {Object? data}) =>
      _guard(() async => ((await _dio.put<dynamic>(path, data: data)).data as Map).cast<String, dynamic>());

  Future<void> delete(String path) => _guard(() async {
    await _dio.delete<dynamic>(path);
  });

  /// Multipart upload of one file field.
  Future<Map<String, dynamic>> upload(
    String path,
    String field,
    File file, {
    Map<String, dynamic>? fields,
    Duration? receiveTimeout,
  }) => _guard(() async {
    final form = FormData.fromMap({
      ...?fields,
      field: await MultipartFile.fromFile(file.path, filename: file.uri.pathSegments.last),
    });
    return unwrapData(
      (await _dio.post<dynamic>(
        path,
        data: form,
        options: Options(receiveTimeout: receiveTimeout),
      )).data,
    );
  });

  /// Downloads a binary (PDF/XLSX) to [savePath].
  Future<void> download(
    String path,
    String savePath, {
    Map<String, dynamic>? query,
    String method = 'GET',
    Object? data,
    CancelToken? cancelToken,
    ProgressCallback? onProgress,
    Duration? receiveTimeout,
  }) => _guard(() async {
    await _dio.download(
      path,
      savePath,
      data: data,
      options: Options(method: method, receiveTimeout: receiveTimeout),
      queryParameters: _clean(query),
      cancelToken: cancelToken,
      onReceiveProgress: onProgress,
    );
  });

  Map<String, dynamic>? _clean(Map<String, dynamic>? q) {
    if (q == null) return null;
    return {
      for (final e in q.entries)
        if (e.value != null && '${e.value}'.isNotEmpty) e.key: e.value,
    };
  }
}

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(ref.watch(dioProvider)));
