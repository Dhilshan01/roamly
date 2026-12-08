# Packages

Only the packages the brief asked for were added. `material_ui` is the one extra: this Flutter version
(3.50) ships the Material widgets as a separate package, so the app needs it to use them.

## App dependencies

| Package | Version | What it does in Roamly | Where | Why this one |
|---|---|---|---|---|
| `flutter_riverpod` | ^3.5.0 | State management and dependency injection: every view model, repository, the database and the sync engine are providers. | everywhere; e.g. `data/repositories/repository_providers.dart`, `features/*/…_providers.dart` | Compile-safe, testable (providers can be overridden in tests), no `BuildContext` needed. Used with the plain `Notifier` API, without code generation, to keep it readable. |
| `go_router` | ^18.1.5 | Declarative routes, the login redirect, the 3-tab shell with one back stack per tab, path parameters (`/trips/:tripId`). | `core/router/app_router.dart` | Flutter team's router; `StatefulShellRoute` gives the tab behaviour without custom code. |
| `dio` | ^5.11.1 | HTTP client for the REST API: base URL, timeouts, JSON, and an interceptor that adds the JWT and reports 401s. | `data/remote/` | Interceptors and typed errors (`DioException`) make the single error mapper (`error_mapper.dart`) simple. |
| `drift` | ^2.35.4 | The local SQLite database: tables, typed queries, transactions and `watch()` streams. | `data/local/` | Reactive queries let the UI update straight from the database (offline-first); transactions keep a row and its outbox entry together. |
| `drift_flutter` | ^0.3.1 | Opens the drift database in the app's folder on Android / iOS (`driftDatabase(name: 'roamly')`). | `data/local/app_database.dart` | The official, one-line way to open a drift database in Flutter. |
| `connectivity_plus` | ^7.3.2 | Tells the sync engine when the network comes back, so it syncs at once instead of waiting for the next retry. | `data/sync/connectivity_service.dart` | Standard plugin. Used only as a **hint**: whether a request works is the real test (being on Wi-Fi doesn't mean the server is reachable). |
| `flutter_secure_storage` | ^11.2.0 | Keeps the JWT and the signed-in user in the Android Keystore / iOS Keychain. | `data/local/session_storage.dart` | A token must not be stored in plain shared preferences or SQLite. |
| `uuid` | ^4.6.0 | Creates the id of every new record on the phone (v4). | `data/repositories/local_first_repository.dart` | Records created offline need a final id at once, so children can reference them; the server accepts client ids. |
| `intl` | ^0.20.3 | Formats dates (`Thu, 24 Dec`), date ranges and money (`LKR 2,500`). | `core/utils/formatters.dart` | Standard Dart formatting library. |
| `material_ui` | ^1.1.0 | The Material 3 widgets and theme. | every UI file | Required by this Flutter SDK version (Material moved out of the core SDK). |
| `cupertino_icons` | ^1.0.8 | Comes with the Flutter template. | not used directly | Kept because it is part of the template and is tree-shaken out of the release build (848 bytes). |

## Development dependencies

| Package | Version | Use |
|---|---|---|
| `drift_dev` + `build_runner` | ^2.35.3 / ^2.17.1 | Generate the drift code (`*.g.dart`) from `tables.dart` and the DAOs: `dart run build_runner build`. This is the only code generation in the project. |
| `mocktail` | ^1.0.5 | Mocks for tests (the API in `sync_service_test.dart`, the `AuthRepository` in `login_screen_test.dart`) without generating code. |
| `flutter_test` | SDK | Unit and widget tests. drift runs on an in-memory database in tests. |
| `flutter_lints` | ^6.0.0 | Lint rules; `flutter analyze` reports zero issues. |

## Considered and not used

- **riverpod_generator / freezed / json_serializable**: they save typing but add generated code that is
  harder to explain. Models and providers are written by hand.
- **shared_preferences**: not needed. Small settings (last sync time) live in the drift `meta` table, the
  theme choice is kept in memory, and the token is in secure storage.
- **A photo / image picker**: journal photos were left out (allowed by the brief); `photo_url` stays null.
