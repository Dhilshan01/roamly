// Stores the JWT and the user in flutter_secure_storage (Android Keystore /
// iOS Keychain), so the session survives app restarts and the token is not
// kept in plain text.
//
// The token is also cached in memory (`token`), because the dio interceptor
// needs it synchronously on every request.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/models/user.dart';

class SessionStorage {
  SessionStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';

  String? _token;

  /// The current token, or null when logged out.
  String? get token => _token;

  // Fired when the server rejects our token (401). AuthNotifier listens to it.
  // A stream keeps the data layer independent of the UI/auth state code.
  final _expired = StreamController<void>.broadcast();
  Stream<void> get onExpired => _expired.stream;
  void notifyExpired() => _expired.add(null);

  /// Loads the saved session. Returns null if there is none (or it is unreadable).
  Future<User?> load() async {
    try {
      final token = await _storage.read(key: _tokenKey);
      final userJson = await _storage.read(key: _userKey);
      if (token == null || userJson == null) return null;
      _token = token;
      return User.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
    } catch (_) {
      // Corrupted storage (e.g. restored from a backup on another phone):
      // treat it as logged out rather than crashing on startup.
      await clear();
      return null;
    }
  }

  /// The last user saved on this phone, even if their token has expired.
  /// Used to notice when a DIFFERENT user logs in.
  Future<User?> savedUser() async {
    try {
      final userJson = await _storage.read(key: _userKey);
      if (userJson == null) return null;
      return User.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String token, User user) async {
    _token = token;
    await _storage.write(key: _tokenKey, value: token);
    await saveUser(user);
  }

  Future<void> saveUser(User user) =>
      _storage.write(key: _userKey, value: jsonEncode(user.toJson()));

  /// Removes only the token (session expired) but remembers who the user was.
  Future<void> clearToken() async {
    _token = null;
    await _storage.delete(key: _tokenKey);
  }

  Future<void> clear() async {
    _token = null;
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }

  void dispose() => _expired.close();
}

/// One SessionStorage for the whole app.
final sessionStorageProvider = Provider<SessionStorage>((ref) {
  final storage = SessionStorage();
  ref.onDispose(storage.dispose);
  return storage;
});
