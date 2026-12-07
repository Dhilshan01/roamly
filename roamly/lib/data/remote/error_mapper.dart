// Turns a DioException into our own AppException.
//
// The backend always answers errors in the same envelope:
//   { "error": { "code": "VALIDATION_ERROR", "message": "...", "details": ... } }
// so this is the ONE place where that format is parsed.

import 'package:dio/dio.dart';

import '../../core/errors/app_exception.dart';

AppException mapDioException(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return const AppException(
        AppErrorType.timeout,
        'The server is taking too long to respond. Please try again.',
      );

    case DioExceptionType.connectionError:
      // DNS failure, connection refused, no network at all...
      return const AppException(
        AppErrorType.network,
        "Can't reach the server. Check your internet connection.",
      );

    case DioExceptionType.badResponse:
      return _mapResponse(e.response);

    case DioExceptionType.badCertificate:
      return const AppException(
        AppErrorType.network,
        'Secure connection to the server failed.',
      );

    case DioExceptionType.cancel:
      return const AppException(AppErrorType.unknown, 'Request cancelled.');

    case DioExceptionType.unknown:
      // On mobile, a SocketException (e.g. airplane mode) often arrives here.
      final text = e.error?.toString() ?? '';
      if (text.contains('SocketException') ||
          text.contains('Connection') ||
          text.contains('HandshakeException')) {
        return const AppException(
          AppErrorType.network,
          "Can't reach the server. Check your internet connection.",
        );
      }
      return const AppException(
        AppErrorType.unknown,
        'Something went wrong. Please try again.',
      );
  }
}

/// Maps an HTTP error response (4xx/5xx) using the backend's error envelope.
AppException _mapResponse(Response<dynamic>? response) {
  final status = response?.statusCode ?? 0;

  // Read { error: { code, message, details } } if it is there.
  String? code;
  String? message;
  Object? details;
  final body = response?.data;
  if (body is Map && body['error'] is Map) {
    final error = body['error'] as Map;
    code = error['code']?.toString();
    message = error['message']?.toString();
    details = error['details'];
  }

  if (status == 400) {
    // zod errors arrive as details: [{ field: "email", message: "..." }, ...]
    final fieldErrors = <String, String>{};
    if (details is List) {
      for (final item in details) {
        if (item is Map && item['field'] != null) {
          fieldErrors[item['field'].toString()] =
              item['message']?.toString() ?? 'Invalid value';
        }
      }
    }
    return AppException(
      AppErrorType.validation,
      // Prefer a specific field message over the generic "Some fields are invalid".
      fieldErrors.length == 1
          ? fieldErrors.values.first
          : (message ?? 'Some fields are invalid.'),
      code: code,
      statusCode: status,
      fieldErrors: fieldErrors,
      details: details,
    );
  }
  if (status == 401) {
    return AppException(
      AppErrorType.unauthorized,
      code == 'INVALID_CREDENTIALS'
          ? (message ?? 'Email or password is incorrect.')
          : 'Your session has expired. Please log in again.',
      code: code,
      statusCode: status,
    );
  }
  if (status == 404) {
    return AppException(
      AppErrorType.notFound,
      message ?? 'Not found.',
      code: code,
      statusCode: status,
    );
  }
  if (status == 409) {
    return AppException(
      AppErrorType.conflict,
      message ?? 'This was changed somewhere else.',
      code: code,
      statusCode: status,
      details: details,
    );
  }
  if (status >= 500) {
    return AppException(
      AppErrorType.server,
      'The server had a problem. Please try again later.',
      code: code,
      statusCode: status,
    );
  }
  return AppException(
    AppErrorType.unknown,
    message ?? 'Something went wrong (HTTP $status).',
    code: code,
    statusCode: status,
  );
}
