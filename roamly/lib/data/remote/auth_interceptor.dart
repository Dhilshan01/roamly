// A dio interceptor runs on EVERY request/response, so auth is handled in
// one place instead of in each API call.
//
//  - onRequest: adds "Authorization: Bearer <token>" when we have a token.
//  - onError:   if the server says our token is invalid/expired (401 on a
//               request that carried a token), tell the app to log out.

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
    // A 401 from /auth/login (wrong password) is NOT a session problem,
    // which is why we only react when the request actually carried a token.
    if (err.response?.statusCode == 401 && sentToken) {
      onUnauthorized();
    }
    handler.next(err); // let the caller still receive the error
  }
}
