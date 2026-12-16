import 'package:dio/dio.dart';

class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.readToken, required this.onUnauthorized});

  /// Returns the current JWT (or null when logged out).
  final String? Function() readToken;

  /// Called when the server rejects our token.
  final void Function() onUnauthorized;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = readToken();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final sentToken = err.requestOptions.headers['Authorization'] != null;
    if (err.response?.statusCode == 401 && sentToken) {
      onUnauthorized();
    }
    handler.next(err); // let the caller still receive the error
  }
}
