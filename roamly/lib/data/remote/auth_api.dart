// HTTP calls for /api/auth/*. Only knows URLs and JSON, nothing about storage.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/user.dart';
import 'api_client.dart';

/// What login/register return: the user plus the JWT to send on later requests.
class AuthResult {
  const AuthResult({required this.user, required this.token});
  final User user;
  final String token;
}

class AuthApi {
  AuthApi(this._client);
  final ApiClient _client;

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final data = await _client.post('/auth/login', {
      'email': email,
      'password': password,
    });
    return _toResult(data);
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final data = await _client.post('/auth/register', {
      'name': name,
      'email': email,
      'password': password,
    });
    return _toResult(data);
  }

  /// GET /auth/me: checks the token is still valid and returns fresh user details.
  Future<User> me() async {
    final data = await _client.get('/auth/me');
    return User.fromJson(Map<String, dynamic>.from(data as Map));
  }

  AuthResult _toResult(dynamic data) {
    final map = Map<String, dynamic>.from(data as Map);
    return AuthResult(
      user: User.fromJson(Map<String, dynamic>.from(map['user'] as Map)),
      token: map['token'] as String,
    );
  }
}

final authApiProvider = Provider<AuthApi>(
  (ref) => AuthApi(ref.watch(apiClientProvider)),
);
