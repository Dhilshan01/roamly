// A thin wrapper around dio, shared by every *Api class.
//
// It does three jobs so the API classes don't have to:
//  1. Configures dio (base URL, timeouts, JSON, the auth interceptor).
//  2. Unwraps the backend's success envelope { "data": ... } and returns `data`.
//  3. Converts every DioException into a friendly AppException.

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../local/session_storage.dart';
import 'auth_interceptor.dart';
import 'error_mapper.dart';

class ApiClient {
  ApiClient({
    required String? Function() readToken,
    required void Function() onUnauthorized,
    String baseUrl = AppConfig.apiBaseUrl,
  }) : dio = Dio(
         BaseOptions(
           baseUrl: baseUrl,
           connectTimeout: AppConfig.connectTimeout,
           sendTimeout: AppConfig.sendTimeout,
           receiveTimeout: AppConfig.receiveTimeout,
           contentType: Headers.jsonContentType,
           responseType: ResponseType.json,
         ),
       ) {
    dio.interceptors.add(
      AuthInterceptor(readToken: readToken, onUnauthorized: onUnauthorized),
    );
  }

  final Dio dio;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => dio.get<dynamic>(path, queryParameters: query));

  Future<dynamic> post(String path, Map<String, dynamic> body) =>
      _send(() => dio.post<dynamic>(path, data: body));

  Future<dynamic> put(String path, Map<String, dynamic> body) =>
      _send(() => dio.put<dynamic>(path, data: body));

  Future<dynamic> patch(String path, Map<String, dynamic> body) =>
      _send(() => dio.patch<dynamic>(path, data: body));

  Future<dynamic> delete(String path, {Map<String, dynamic>? query}) =>
      _send(() => dio.delete<dynamic>(path, queryParameters: query));

  /// Runs the request, returns the `data` part of the response,
  /// and turns any failure into an AppException.
  Future<dynamic> _send(Future<Response<dynamic>> Function() request) async {
    try {
      final response = await request();
      final body = response.data;
      if (body is Map && body.containsKey('data')) return body['data'];
      return body;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}

/// The shared ApiClient. It reads the token from SessionStorage, and when the
/// server rejects the token it notifies SessionStorage, which AuthNotifier
/// listens to (so it can log the user out with a message).
final apiClientProvider = Provider<ApiClient>((ref) {
  final session = ref.watch(sessionStorageProvider);
  return ApiClient(
    readToken: () => session.token,
    onUnauthorized: session.notifyExpired,
  );
});
