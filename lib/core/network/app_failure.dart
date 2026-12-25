import 'package:dio/dio.dart';

/// A failure the UI can show. Repositories throw these; raw Dio errors never
/// reach the presentation layer.
sealed class AppFailure implements Exception {
  const AppFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

class NetworkFailure extends AppFailure {
  const NetworkFailure([super.message = 'No internet connection. Please check and retry.']);
}

class TimeoutFailure extends AppFailure {
  const TimeoutFailure([super.message = 'The server took too long to respond. Please retry.']);
}

class UnauthorizedFailure extends AppFailure {
  const UnauthorizedFailure([super.message = 'Your session has expired. Please log in again.']);
}

class ForbiddenFailure extends AppFailure {
  const ForbiddenFailure(super.message, {this.code});
  final String? code;
}

class NotFoundFailure extends AppFailure {
  const NotFoundFailure([super.message = 'The record was not found. It may have been removed.']);
}

/// 409 or a domain error carrying a machine `code` (e.g. LEDGER_IN_USE).
class ConflictFailure extends AppFailure {
  const ConflictFailure(super.message, {this.code});
  final String? code;
}

/// 422 validation error with per-field messages (Laravel shape).
class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message, {this.fieldErrors = const {}, this.code});
  final Map<String, List<String>> fieldErrors;
  final String? code;

  /// First error message for [field], or null.
  String? forField(String field) {
    final list = fieldErrors[field];
    return (list == null || list.isEmpty) ? null : list.first;
  }
}

class RateLimitFailure extends AppFailure {
  const RateLimitFailure([super.message = 'Too many requests. Please wait a moment and retry.']);
}

class ServerFailure extends AppFailure {
  const ServerFailure([super.message = 'Something went wrong on the server. Please retry.']);
}

class CancelledFailure extends AppFailure {
  const CancelledFailure() : super('Cancelled');
}

/// Friendly messages for known domain error codes from the API.
const Map<String, String> kDomainErrorMessages = {
  'UNBALANCED_VOUCHER': 'Total debit must equal total credit.',
  'FY_LOCKED': 'This financial year is locked. Unlock it in Settings to make changes.',
  'LEDGER_IN_USE': 'This ledger is used in transactions and cannot be deleted.',
  'GROUP_IN_USE': 'This group has sub-groups or ledgers and cannot be deleted.',
  // An older server; the app never says why (Akash, 25 Dec).
  'PLAN_LIMIT': "This isn't available for your account.",
  'INSUFFICIENT_STOCK': 'Quantity is more than the available stock.',
};

/// Maps any error into an [AppFailure].
AppFailure mapError(Object error) {
  if (error is AppFailure) return error;
  if (error is! DioException) return ServerFailure(error.toString());

  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return const TimeoutFailure();
    case DioExceptionType.connectionError:
      return const NetworkFailure();
    case DioExceptionType.cancel:
      return const CancelledFailure();
    case DioExceptionType.badCertificate:
      return const NetworkFailure('Secure connection failed.');
    case DioExceptionType.badResponse:
    case DioExceptionType.unknown:
      break;
  }

  final response = error.response;
  if (response == null) return const NetworkFailure();
  final status = response.statusCode ?? 0;
  final body = response.data;
  String? message;
  String? code;
  Map<String, List<String>> fieldErrors = {};
  if (body is Map) {
    message = body['message']?.toString();
    code = body['code']?.toString();
    final errors = body['errors'];
    if (errors is Map) {
      fieldErrors = {
        for (final e in errors.entries)
          e.key.toString(): e.value is List
              ? (e.value as List).map((x) => x.toString()).toList()
              : [e.value.toString()],
      };
    }
  }
  final friendly = code != null ? kDomainErrorMessages[code] : null;
  final text = friendly ?? message;

  return switch (status) {
    401 => const UnauthorizedFailure(),
    403 => ForbiddenFailure(text ?? 'You are not allowed to do this.', code: code),
    404 => const NotFoundFailure(),
    409 => ConflictFailure(text ?? 'This action conflicts with existing data.', code: code),
    422 => ValidationFailure(
      fieldErrors.isNotEmpty && friendly == null
          ? fieldErrors.values.first.first
          : (text ?? 'Please correct the highlighted fields.'),
      fieldErrors: fieldErrors,
      code: code,
    ),
    426 => ServerFailure(text ?? 'Please update the app to continue.'),
    429 => const RateLimitFailure(),
    _ => ServerFailure(
      status >= 500 ? 'Something went wrong on the server. Please retry.' : (text ?? 'Request failed ($status).'),
    ),
  };
}
