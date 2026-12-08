// AuthRepository: the only class that knows HOW we log in and where the
// session is kept. View models call it; it calls AuthApi (network),
// SessionStorage (secure storage on the phone) and, on logout, clears the
// local database so the next user can't see this user's data.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/user.dart';
import '../local/app_database.dart';
import '../local/session_storage.dart';
import '../remote/auth_api.dart';

class AuthRepository {
  AuthRepository(this._api, this._session, this._db);

  final AuthApi _api;
  final SessionStorage _session;
  final AppDatabase _db;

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
    await _startSession(result);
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
    await _startSession(result);
    return result.user;
  }

  /// Saves the new session. If the phone still holds data of a DIFFERENT user
  /// (their session expired without a logout), that data is wiped first.
  Future<void> _startSession(AuthResult result) async {
    final previous = await _session.savedUser();
    if (previous != null && previous.id != result.user.id) {
      await _db.clearAllData();
    }
    await _session.save(result.token, result.user);
  }

  /// Asks the server for fresh user details (and so checks the token).
  /// Throws AppException when offline or when the token is no longer valid.
  Future<User> refreshProfile() async {
    final user = await _api.me();
    await _session.saveUser(user);
    return user;
  }

  /// Number of local changes not yet sent to the server (the logout screen
  /// warns about them, because logging out deletes them).
  Future<int> unsyncedChangeCount() => _db.outboxDao.countAll();

  /// The token expired: forget it, but keep the local data so unsynced
  /// changes are not lost if the same user logs back in.
  Future<void> expireSession() => _session.clearToken();

  /// Full logout: forget the token and the user, and empty the local database.
  Future<void> logout() async {
    await _session.clear();
    await _db.clearAllData();
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(authApiProvider),
    ref.watch(sessionStorageProvider),
    ref.watch(appDatabaseProvider),
  ),
);
