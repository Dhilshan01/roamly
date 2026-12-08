# Roamly architecture

Roamly is an **offline-first** Flutter app. The **local SQLite database (drift) is the source of truth
for the UI**: every screen reads from it, and every write goes to it first. A background **sync engine**
keeps it in step with the backend (Express + PostgreSQL), which is the source of truth between devices.

The app uses **MVVM** with **Riverpod** (plain `Notifier` / `AsyncNotifier` / `StreamProvider`, no code
generation) and **go_router**.

## 1. Layers

```mermaid
flowchart TB
    subgraph View["View (features/*, shared/widgets)"]
        Screens["Screens and widgets<br/>DashboardScreen, TripsScreen, TripDetailScreen,<br/>ItineraryTab, ExpensesTab, JournalTab, PackingTab, forms"]
        Components["Custom components<br/>ItineraryTimeline, BudgetRing, SyncStatusBadge,<br/>AppTextField, EmptyState, OfflineBanner"]
    end

    subgraph ViewModel["ViewModel (Riverpod)"]
        VMs["Notifiers<br/>AuthNotifier, TripsViewModel, *FormViewModel,<br/>PackingViewModel, SyncStatusNotifier"]
        Streams["StreamProviders<br/>tripsProvider, tripStopsProvider, tripExpensesProvider,<br/>dashboardProvider (computed locally)"]
    end

    subgraph Data["Data layer (data/)"]
        Repos["Repositories<br/>Trip / Stop / Expense / Journal / Packing / Auth"]
        DB[("drift SQLite<br/>5 data tables + outbox,<br/>meta, conflict_notices")]
        Sync["SyncService<br/>push outbox, pull changes,<br/>conflicts, retry with backoff"]
        Conn["ConnectivityService<br/>(connectivity_plus)"]
        Api["dio ApiClient<br/>ResourceApi, SyncApi, AuthApi<br/>+ AuthInterceptor (JWT)"]
        Secure["flutter_secure_storage<br/>(JWT + user)"]
    end

    Backend["Backend: Express 5 REST API"]
    PG[("PostgreSQL")]

    Screens -- "user actions (ref.read)" --> VMs
    Screens -- "ref.watch" --> Streams
    VMs --> Repos
    Streams -- "watch() queries" --> DB
    Repos -- "row + outbox entry<br/>in ONE transaction" --> DB
    Repos -- "onLocalChange: scheduleSync()" --> Sync
    Conn -- "network is back" --> Sync
    Sync <--> DB
    Sync --> Api
    Api --> Backend
    Backend --> PG
    Api -. "token" .- Secure
```

**Rules**

| Layer | Does | Never does |
|---|---|---|
| View | Draws state, forwards taps to a view model, shows snackbars | HTTP, SQL, business rules |
| ViewModel | Holds screen state (`SaveState`, filters), calls repositories, turns errors into messages | Talks to dio or drift directly |
| Repository | Writes the local row and its outbox entry together; reads with `watch()` streams | Waits for the network |
| SyncService | Sends the outbox, pulls changes, resolves conflicts | Is called by the UI for normal writes |
| Domain (`domain/`) | Pure Dart rules: budget, itinerary days, NOW/NEXT, dashboard, packing progress | Imports Flutter |

`ref.watch` is used in `build()` (subscribe and rebuild), `ref.read` in callbacks (one-off calls).

## 2. Folders (`lib/`)

| Folder | Contents |
|---|---|
| `main.dart` | `ProviderScope` + `MaterialApp.router` |
| `core/config` | `AppConfig`: `API_BASE_URL` dart-define, timeouts, currencies |
| `core/errors` | `AppException`: one friendly error type for the whole app |
| `core/router` | `routerProvider`: every route, the auth redirect, the 3-tab shell |
| `core/theme` | Light / dark theme, `themeModeProvider` |
| `core/utils` | `Validators`, `Formatters`, `Dates` |
| `data/remote` | dio `ApiClient`, `AuthInterceptor`, `error_mapper`, `ResourceApi`, `SyncApi`, `AuthApi` |
| `data/local` | drift `AppDatabase`, `tables.dart`, one DAO per table, `SessionStorage` |
| `data/repositories` | `LocalFirstRepository.saveAndQueue()` and the five resource repositories |
| `data/sync` | `outbox.dart` (coalescing), `SyncService`, `ConnectivityService`, `sync_status.dart` |
| `domain/` | Models (which are also the drift rows) and pure rules (`budget`, `itinerary`, `dashboard`, `packing`) |
| `features/<feature>/` | Screens, view models, providers and widgets of one feature |
| `shared/` | Reused widgets, `FormViewModel`, `category_styles.dart` |

## 3. Writing offline

Every write follows the same path (`LocalFirstRepository.saveAndQueue`):

1. In **one drift transaction**: save the row with `sync_status = pending` and add (or merge into) an
   **outbox** entry. Either both are saved or neither is.
2. The UI updates at once, because the screens watch the table.
3. `onLocalChange` asks the sync engine for a sync **2 seconds later** (debounced, so ten quick edits
   cause one sync).

New records get their **UUID on the phone** and are POSTed with it, so the id never changes and child
records (stops, expenses…) can point at a trip that hasn't reached the server yet.

**Outbox coalescing** (`coalesceChanges()` in `data/sync/outbox.dart`): a new change for a record that
already has a queued change is merged into it:

| Queued | New | Result |
|---|---|---|
| create | update / patch | one **create** with the new fields |
| create | delete | **nothing** (never reached the server; the local row is removed) |
| update | update / patch | one **update**, keeping the FIRST base version |
| patch | update | **update** |
| patch | patch | **patch** with both fields |
| update / patch | delete | **delete** with the first base version |
| delete | anything | the **delete** is kept (the record is gone) |

An entry that is being sent right now (`in_flight`) is never merged into; the new change gets its own entry
and is rebased to the new server version when the first one succeeds.

## 4. Syncing

`SyncService.syncNow()` runs **push, then pull**. Only one sync runs at a time (`_running`; a request during
a run sets `_runAgain`).

**Push**: outbox entries oldest first (FIFO, so a trip is created before its stops). Each request carries
the `version` the change was based on.

| Server answer | What the app does |
|---|---|
| 2xx | Save the server's copy (new version) as `synced`, remove the entry, rebase later entries |
| **409 VERSION_CONFLICT** | **Server wins**: save the server copy (status `conflict`), drop all queued changes for that record, add a conflict notice (snackbar + sync sheet) |
| 404 | The record is gone on the server: drop the change and the local row |
| 400 / other 4xx | Mark the entry **failed** (kept, shown in Profile with its error; Retry / Discard) and carry on with other records |
| No network, timeout, 5xx | Stop; retry later with backoff (5 s × 2ⁿ, at most 5 minutes) |
| 401 | Stop; the auth layer logs the user out |

**Pull**: `GET /sync/changes?since=<last server time>` returns every row changed since then (including
soft-deleted ones). Each row is saved locally **unless that record still has a queued change** (the local
edit wins until it is pushed) or it belongs to a trip that is queued for deletion. The new `serverTime` is
stored in `meta`.

**Triggers**: app start / login, the network coming back (connectivity_plus, used only as a hint: the
request itself decides), 2 s after any local write, pull-to-refresh on the dashboard, "Sync now", and the
backoff timer.

**Status**: `syncStatusProvider` combines the engine's run state with database streams (pending count,
failed changes, notices). `SyncStatusBadge`, `OfflineBanner` and the Profile sync section all read it.

### Offline edit, reconnect and a conflict

The user renames a trip and adds an expense while offline. Meanwhile the same trip was edited on another
device.

```mermaid
sequenceDiagram
    autonumber
    actor U as User
    participant UI as Screen
    participant R as Repository
    participant DB as drift (local DB)
    participant S as SyncService
    participant API as Backend API

    Note over U,API: Offline
    U->>UI: Rename trip "Kandy" to "Kandy & Ella"
    UI->>R: updateTrip(trip)
    R->>DB: transaction: trips row (pending, version 2) + outbox UPDATE (baseVersion 2)
    DB-->>UI: watch() stream: new title shown at once
    U->>UI: Add expense LKR 2,500
    UI->>R: createExpense(...)
    R->>DB: transaction: expenses row (pending) + outbox CREATE
    R->>S: scheduleSync() (2 s debounce)
    S->>API: push fails: no network
    S->>S: recordRetry, wait (backoff), status "offline"

    Note over U,API: Connection comes back
    S->>S: connectivity says online, syncNow()
    S->>API: PUT /trips/:id {title, version: 2}
    API-->>S: 409 VERSION_CONFLICT, current = server copy (version 3)
    S->>DB: save server copy (status conflict), drop queued changes for this trip, add notice
    S->>API: POST /trips/:id/expenses {id: our UUID, ...}
    API-->>S: 201 Created (version 1)
    S->>DB: expense row synced, outbox entry removed
    S->>API: GET /sync/changes?since=lastServerTime
    API-->>S: changed rows + serverTime
    S->>DB: upsert rows with no queued change, save serverTime
    DB-->>UI: streams update (server title shown)
    UI-->>U: Snackbar "Someone changed this on another device. Their version was kept." [Details]
```

## 5. Local tables

All five data tables mirror the server tables (same columns, same UUIDs) and add `sync_status`. Calendar
dates are stored as `YYYY-MM-DD` text (like the server), timestamps as ISO text. Deletes are **soft**
(`deleted_at`) so they can be synced.

Every data table also has these **sync columns**: `version` (int, default 1), `created_at`, `updated_at`,
`deleted_at` (nullable), `sync_status` (`synced` / `pending` / `conflict`).

| Table | Fields (plus the sync columns) |
|---|---|
| `trips` | `id` (UUID, PK), `title`, `destination`, `start_date`, `end_date`, `budget` (real, default 0), `currency` (default LKR), `cover_image` (nullable) |
| `stops` | `id` (PK), `trip_id` (indexed), `day_no`, `title`, `location`, `lat`, `lng`, `start_time` (`HH:mm`), `notes`, `order_index` |
| `expenses` | `id` (PK), `trip_id` (indexed), `stop_id` (nullable), `amount`, `currency`, `category` (food / transport / accommodation / activities / shopping / other), `paid_on`, `note` |
| `journal_entries` | `id` (PK), `trip_id` (indexed), `stop_id`, `text`, `mood` (amazing / good / okay / tired / bad, nullable), `photo_url` (always null), `lat`, `lng`, `entry_date` |
| `packing_items` | `id` (PK), `trip_id` (indexed), `name`, `category` (clothes / toiletries / electronics / documents / health / other), `is_packed` |
| `outbox` | `id` (auto-increment = FIFO order), `entity`, `record_id`, `parent_id` (the trip, for child POST URLs), `operation` (create / update / patch / delete), `payload` (JSON), `base_version`, `attempts`, `last_error`, `failed`, `in_flight`, `created_at` |
| `meta` | `key` (PK), `value`: `last_server_time`, `last_synced_at` |
| `conflict_notices` | `id` (auto-increment), `entity`, `record_id`, `title`, `message`, `created_at` |

The domain models **are** the drift rows (`@UseRowClass`), so there is one class per record, not two.

## 6. Navigation

`StatefulShellRoute.indexedStack` with three tabs (Home, Trips, Profile); each tab keeps its own back
stack. `AppShell` shows a bottom `NavigationBar` on phones and a `NavigationRail` from 840 px. Forms open
full-screen on the root navigator.

| Route | Screen |
|---|---|
| `/splash` | Shown while the saved session is restored |
| `/login`, `/register` | Auth (the router redirects here when logged out) |
| `/home` | Dashboard |
| `/trips`, `/trips/new`, `/trips/:tripId`, `/trips/:tripId/edit` | Trips list, trip form, trip detail (4 tabs) |
| `/trips/:tripId/stops/new?day=`, `/trips/:tripId/stops/:stopId` | Stop form |
| `/trips/:tripId/expenses/new`, `/trips/:tripId/expenses/:expenseId` | Expense form |
| `/trips/:tripId/journal/new`, `/trips/:tripId/journal/:entryId` | Journal form |
| `/profile` | Profile, dark mode, sync section, logout |

## 7. Authentication

`AuthNotifier` restores the saved session at start-up **without the network** (offline-first), then
refreshes the profile in the background. The JWT is kept in `flutter_secure_storage` and added to every
request by `AuthInterceptor`. A 401 logs the user out with a message. Logging out stops the sync engine
first, then deletes the token and the local database (the user is warned if changes are still unsynced).
When a different user logs in on the same phone, the previous user's local data is wiped.
