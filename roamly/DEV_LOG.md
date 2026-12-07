# Roamly development log

Problems hit during the build, how they were fixed, and the key design decisions.
Newest phase at the bottom.

## Phase 1: Auth, API client, router guards

**Decisions**
- **One error type (`AppException`)** with an `AppErrorType` enum (network, timeout, unauthorized,
  validation, conflict, notFound, server, unknown). `data/remote/error_mapper.dart` is the only place that
  reads the backend's `{error:{code,message,details}}` envelope, so screens only ever show `e.message`.
- **Token in `flutter_secure_storage`**, also cached in memory, because the dio interceptor needs it
  synchronously on every request.
- **Offline start**: `AuthNotifier.build()` only reads secure storage, with no network call, so a user with a saved
  session gets into the app even when offline. `/auth/me` is then called in the background; failing
  because we are offline is ignored.
- **401 handling without a circular dependency**: the ApiClient can't depend on the AuthNotifier (the
  AuthNotifier depends on the ApiClient through the repository). Instead the interceptor calls
  `SessionStorage.notifyExpired()`, which is a stream that `AuthNotifier` listens to. The data layer stays
  independent of the UI layer.
- **Session expiry vs logout**: an expired token only clears the token, not the user or (later) the local
  database, so unsynced offline changes are not lost. An explicit logout clears everything.
- **Router guard without resetting navigation**: `routerProvider` uses `ref.listen` to copy the auth
  state into a `ValueNotifier` passed as go_router's `refreshListenable`. If the router used `ref.watch`, a
  new GoRouter would be built on every login/logout.
- **Server field errors in forms**: the form view model stores `fieldErrors` from a 400/409 response
  (e.g. `EMAIL_TAKEN` goes under the email field), and each field's validator returns the server error first.

**Problems and fixes**
- *Riverpod 3 automatic retry*: Riverpod 3 retries providers that throw, which would hide errors behind
  silent retries. Fixed by setting `retry: (_, _) => null` on `ProviderScope` (`main.dart`). The sync engine
  has its own retry/backoff.
- *dio 5.11 added `DioExceptionType.transformTimeout`*, which made the `switch` in `error_mapper.dart`
  non-exhaustive (analyzer error). Fixed by treating it as a timeout.
- *Release builds had no network access*: Flutter only puts the `INTERNET` permission in
  `src/debug/AndroidManifest.xml`. Fixed by adding it to `src/main/AndroidManifest.xml`.
- *Cleartext HTTP*: Android blocks `http://` by default. `res/xml/network_security_config.xml` (main)
  allows it only for `10.0.2.2`, `localhost` and `127.0.0.1`, so an HTTPS deployment is unaffected. A
  debug-only override (`src/debug/res/xml/...`) allows any host, so a real phone can reach a laptop's
  LAN IP during development. Android does not accept IP ranges in this file, so a LAN IP has to be added
  by hand for release testing.
- *flutter_secure_storage 11* needs Android minSdk 23 (Flutter's default is higher, so no change was
  needed). It is also why `android:allowBackup="false"` is set: Keystore keys aren't restored from
  backups, so a restored token would fail to decrypt.
- *`path_provider`* was added at first, then removed: `drift_flutter` already finds the database folder.
- *Imports*: the project uses `package:material_ui/material_ui.dart` (Lesson 1 convention, Flutter 3.50's
  Material package) rather than `package:flutter/material.dart`.
