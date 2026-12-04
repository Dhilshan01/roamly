# Roamly architecture

Roamly uses **MVVM** (Model-View-ViewModel) with **Riverpod** for state and **go_router** for navigation.

## Folders (`lib/`)

| Folder | Contents |
|---|---|
| `main.dart` | Entry point: `ProviderScope` + `MaterialApp.router` |
| `core/router/` | `routerProvider`: every route in the app |
| `core/theme/` | `AppTheme` (light/dark) and `themeModeProvider` |
| `data/` | API client, local database, repositories, sync (later lessons) |
| `domain/models/` | Plain data classes: Trip, Stop, Expense, JournalEntry, PackingItem |
| `features/<feature>/` | One folder per feature: screen(s) + view model + feature widgets |
| `shared/widgets/` | Widgets used by more than one feature (e.g. `AppShell`) |

## Layer rules

- **View** = widgets/screens. Display state and forward user actions only. No HTTP or SQL.
- **ViewModel** = Riverpod `Notifier` / `AsyncNotifier` classes. Hold screen state, call repositories.
- **Model** = plain data classes in `domain/models`.
- **Repository** = data layer. The only code that talks to the API or local database.

Dependencies point one way: View → ViewModel → Repository → (API / local DB).
Models are used by every layer.

## Riverpod rules

- Use the plain `Notifier` / `NotifierProvider` API (and `AsyncNotifier` for async state).
  **No** `riverpod_generator` or other code generation.
- `ref.watch` inside `build` methods (subscribe and rebuild on change).
- `ref.read` inside callbacks such as `onPressed` / `onChanged` (one-off access).

## Navigation

- `StatefulShellRoute.indexedStack` with three branches (Home, Trips, Profile),
  so each tab keeps its own navigation stack.
- Full-screen routes that hide the bottom bar (e.g. `/login`) are top-level `GoRoute`s.
