// AuthRepository: the only class that knows HOW we log in and where the
// session is kept. View models call it; it calls AuthApi (network) and
// SessionStorage (secure storage on the phone).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/user.dart';
import '../local/session_storage.dart';
import '../remote/auth_api.dart';

class AuthRepository {
  AuthRepository(this._api, this._session);

  final AuthApi _api;
  final SessionStorage _session;

  /// Called on app start. Returns the saved user WITHOUT going to the network,
  /// so a user with a saved session can open the app while offline.
  Future<User?> restoreSession() => _session.load();

  /// Fired when the server rejects the saved token (see AuthInterceptor).
  Stream<void> get onSessionExpired => _session.onExpired;

  Future<User> login({required String email, required String password}) async {
    final result = await _api.login(
      email: email.trim().toLowerCase(),
      password: password,
    );
    await _session.save(result.token, result.user);
    return result.user;
  }

  Future<User> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final result = await _api.register(
      name: name.trim(),
      email: email.trim().toLowerCase(),
      password: password,
    );
    await _session.save(result.token, result.user);
    return result.user;
  }

  /// Asks the server for fresh user details (and so checks the token).
  /// Throws AppException when offline or when the token is no longer valid.
  Future<User> refreshProfile() async {
    final user = await _api.me();
    await _session.saveUser(user);
    return user;
  }

  /// The token expired: forget it, but keep the local data so unsynced
  /// changes are not lost if the same user logs back in.
  Future<void> expireSession() => _session.clearToken();

  /// Full logout: forget the token and the user.
  Future<void> logout() => _session.clear();
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(authApiProvider),
    ref.watch(sessionStorageProvider),
  ),
);
