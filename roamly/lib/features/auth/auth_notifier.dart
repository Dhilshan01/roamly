// AuthNotifier holds WHO is logged in, for the whole app.
//
// It is an AsyncNotifier because restoring the session from secure storage
// is asynchronous: while it runs the state is AsyncLoading (the router shows
// the splash screen), then it becomes AsyncData(AuthState).
//
// The router watches this provider to decide between /login and /home.
//
// It also starts the sync engine when a user is logged in (after login, or
// on app start with a saved session) and stops it on logout.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/sync/sync_service.dart';
import '../../domain/models/user.dart';

/// The auth state: the user (null = logged out) and an optional message to
/// show on the login screen, e.g. "Your session has expired".
class AuthState {
  const AuthState({this.user, this.message});

  final User? user;
  final String? message;

  bool get isLoggedIn => user != null;
}

class AuthNotifier extends AsyncNotifier<AuthState> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);
  SyncService get _sync => ref.read(syncServiceProvider);

  @override
  Future<AuthState> build() async {
    final repo = ref.watch(authRepositoryProvider);

    // If any API call is rejected with 401, log out with a message.
    final sub = repo.onSessionExpired.listen((_) => _expire());
    ref.onDispose(sub.cancel);

    // Offline-first: a saved session is enough to enter the app, no network needed.
    final user = await repo.restoreSession();
    if (user != null) {
      // Check the token / refresh the name in the background. If we are
      // offline this simply fails quietly and the user stays logged in.
      unawaited(_refreshProfile());
      // Sync on app start (works offline too: it just fails and retries later).
      unawaited(_sync.start());
    }
    return AuthState(user: user);
  }

  /// Throws AppException on failure, so the login form can show the error.
  Future<void> login(String email, String password) async {
    final user = await _repo.login(email: email, password: password);
    state = AsyncData(AuthState(user: user));
    unawaited(_sync.start());
  }

  Future<void> register(String name, String email, String password) async {
    final user = await _repo.register(
      name: name,
      email: email,
      password: password,
    );
    state = AsyncData(AuthState(user: user));
    unawaited(_sync.start());
  }

  /// How many local changes would be lost by logging out now.
  Future<int> unsyncedChangeCount() => _repo.unsyncedChangeCount();

  /// Logs out and deletes this user's local data. The sync engine is stopped
  /// FIRST, so a running sync can't write rows back after the wipe.
  Future<void> logout() async {
    _sync.stop();
    await _repo.logout();
    state = const AsyncData(AuthState());
  }

  Future<void> _refreshProfile() async {
    try {
      final user = await _repo.refreshProfile();
      if (ref.mounted && state.value?.isLoggedIn == true) {
        state = AsyncData(AuthState(user: user));
      }
    } on AppException {
      // Offline or server down: ignore. A 401 is handled by _expire()
      // through the onSessionExpired stream.
    }
  }

  Future<void> _expire() async {
    if (state.value?.isLoggedIn != true) return; // already logged out
    _sync.stop();
    await _repo.expireSession();
    if (!ref.mounted) return;
    state = const AsyncData(
      AuthState(message: 'Your session has expired. Please log in again.'),
    );
  }
}

final authProvider = AsyncNotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
