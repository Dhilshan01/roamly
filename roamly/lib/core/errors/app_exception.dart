// One error type for the whole app.
//
// The data layer turns every failure (no internet, timeout, a 4xx/5xx from
// the backend...) into an AppException. The UI then only has to show
// `exception.message`, which is always a friendly sentence, never a raw
// stack trace or DioException.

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

  /// Friendly, human-readable message that is safe to show in the UI.
  final String message;

  /// The backend's error code, e.g. "EMAIL_TAKEN" or "VERSION_CONFLICT".
  final String? code;

  /// HTTP status code, when the error came from an HTTP response.
  final int? statusCode;

  /// Per-field messages from a 400 VALIDATION_ERROR, e.g. {"email": "Enter a valid email"}.
  final Map<String, String> fieldErrors;

  /// The raw `details` of the backend error (for a VERSION_CONFLICT this is
  /// `{ current: {...server copy...} }`).
  final Object? details;

  /// True for errors where trying again later may succeed: the request never
  /// reached the server or the server had a temporary problem.
  bool get isRetryable =>
      type == AppErrorType.network ||
      type == AppErrorType.timeout ||
      type == AppErrorType.server;

  /// The server's current copy of a record, sent with a 409 VERSION_CONFLICT.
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
