enum AppErrorType {
  network, // no internet / server unreachable
  timeout, // the server did not answer in time
  unauthorized, // 401: bad credentials, or the token is missing/expired
  validation, // 400: the request data was rejected (see fieldErrors)
  conflict, // 409: e.g. VERSION_CONFLICT or EMAIL_TAKEN
  notFound, // 404
  server, // 5xx
  unknown, // anything else
}

class AppException implements Exception {
  const AppException(
    this.type,
    this.message, {
    this.code,
    this.statusCode,
    this.fieldErrors = const {},
    this.details,
  });

  final AppErrorType type;


  final String message;
  final String? code;
  final int? statusCode;
  final Map<String, String> fieldErrors;
  final Object? details;


  bool get isRetryable =>
      type == AppErrorType.network ||
      type == AppErrorType.timeout ||
      type == AppErrorType.server;


  Map<String, dynamic>? get conflictCurrent {
    final d = details;
    if (d is Map && d['current'] is Map) {
      return Map<String, dynamic>.from(d['current'] as Map);
    }
    return null;
  }

  @override
  String toString() => 'AppException($type, $code, $statusCode): $message';
}
