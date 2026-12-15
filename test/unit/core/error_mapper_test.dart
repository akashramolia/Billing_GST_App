import 'package:aristo_billing/core/network/app_failure.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _resp(int status, Object? body) {
  final req = RequestOptions(path: '/x');
  return DioException(
    requestOptions: req,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: req, statusCode: status, data: body),
  );
}

void main() {
  test('422 maps field errors', () {
    final f = mapError(
      _resp(422, {
        'message': 'The given data was invalid.',
        'errors': {
          'gstin': ['Invalid GSTIN.'],
        },
      }),
    );
    expect(f, isA<ValidationFailure>());
    expect((f as ValidationFailure).forField('gstin'), 'Invalid GSTIN.');
    expect(f.message, 'Invalid GSTIN.');
  });

  test('domain code gets friendly message', () {
    final f = mapError(_resp(409, {'message': 'x', 'code': 'LEDGER_IN_USE'}));
    expect(f, isA<ConflictFailure>());
    expect(f.message, contains('used in transactions'));
  });

  test('401, 404, 429, 500 and network', () {
    expect(mapError(_resp(401, null)), isA<UnauthorizedFailure>());
    expect(mapError(_resp(404, null)), isA<NotFoundFailure>());
    expect(mapError(_resp(429, null)), isA<RateLimitFailure>());
    expect(mapError(_resp(500, null)), isA<ServerFailure>());
    expect(
      mapError(DioException(requestOptions: RequestOptions(), type: DioExceptionType.connectionError)),
      isA<NetworkFailure>(),
    );
  });
}
