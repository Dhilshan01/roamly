# Roamly

An **offline-first trip planner and travel journal** for Android and iOS, built with Flutter.
Plan a trip day by day, track spending against a budget, keep a journal and tick off a packing list,
with or without an internet connection. Changes are saved on the phone first and synced with the
backend when a connection is available.

CI6330 Mobile Application Development, Coursework 2.

## Features

| Screen | What it does |
|---|---|
| **Login / Register** | Validated forms; the session is kept in secure storage, so the app opens offline. |
| **Dashboard** | Greeting, the current or next trip with a countdown, **BudgetRing**, quick stats (trips, upcoming stops, journal entries, packing progress), the next 3 stops, sync badge, offline banner. Pull down to sync. |
| **Trips** | Search by title or destination, filter All / Upcoming / Ongoing / Past, budget bar per trip, add / edit / delete. |
| **Trip detail** | Four tabs: |
| · Itinerary | Day-by-day **ItineraryTimeline** with NOW / NEXT highlighting; add, edit and delete stops. |
| · Expenses | Spent vs budget, a bar per category, expenses grouped by date; add, edit, swipe to delete. |
| · Journal | Entries newest first with mood and linked stop, mood filter; add, edit, swipe to delete. |
| · Packing | Checklist grouped by category with a progress bar, quick add, tap to tick (PATCH), long-press to edit, swipe to delete. |
| **Profile** | Name and email, dark mode, the **sync section** (connection, last synced, waiting / failed changes with their errors, Retry / Discard, Sync now) and logout (with a warning if changes are unsynced). |

Custom components: `ItineraryTimeline`, `BudgetRing` (CustomPainter, animated, teal → amber at 75% → red
at 100%), `SyncStatusBadge`, `AppTextField`, `EmptyState` (plus `OfflineBanner` and `SaveButton`).

## How it works (short version)

- **Local first**: every screen reads from a local SQLite database (drift) through `watch()` streams.
  Every write saves the row **and** an outbox entry in one transaction, so the UI updates at once.
- **Sync**: the `SyncService` sends the outbox oldest-first, then pulls `/sync/changes`. On a
  **409 conflict the server wins** and the user gets a notice. Network errors are retried with backoff.
- **MVVM + Riverpod**: View → ViewModel (Notifier) → Repository → database / API.

Full details, diagrams and the local table fields: [ARCHITECTURE.md](ARCHITECTURE.md).

## Requirements

- Flutter **3.50** (Dart 3.14) and an Android emulator or device (iOS also supported)
- Node.js **20+** and Docker (for the backend's PostgreSQL), or any PostgreSQL 14+

## Running the backend

The API lives in [`../backend`](../backend) (Express 5 + PostgreSQL).

```bash
cd backend
cp .env.example .env          # then set JWT_SECRET (the file explains how to generate one)
docker compose up -d          # PostgreSQL 16 on localhost:5432 (user/password/db: roamly)
npm install
npm run migrate               # creates the tables
npm run dev                   # http://localhost:4000/api, restarts on file changes
```

**Online database (Supabase).** The project's online database is a hosted PostgreSQL on
[Supabase](https://supabase.com). Only the connection changes, the backend code is the same. In
`backend/.env` set `DATABASE_URL` to the project's **Session pooler** connection string (host
`…pooler.supabase.com`, port 5432) and `DB_SSL=true`, then run `npm run migrate` once. The rows can be
seen in Supabase's Table Editor. (The direct connection string is IPv6-only, so the pooler is used.)

So Roamly has two databases: the **offline** one (SQLite on the phone, what the screens read) and the
**online** one (PostgreSQL on Supabase, shared between devices). The sync engine keeps them in step.

## Running the app

```bash
cd roamly
flutter pub get
dart run build_runner build   # generates the drift code (*.g.dart)
flutter run                   # uses http://10.0.2.2:4000/api by default
```

`10.0.2.2` is the computer running the backend, as seen from the **Android emulator**. For another target,
pass the API address at build time:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:4000/api   # a real phone on the same Wi-Fi
```

(Plain `http://` is only allowed for `10.0.2.2`, `localhost` and `127.0.0.1` in release builds. For a
phone on Wi-Fi, add the laptop's IP to `android/app/src/main/res/xml/network_security_config.xml` or use
HTTPS.)

## Tests

```bash
flutter analyze   # 0 issues
flutter test      # 38 tests
```

Unit tests cover the validators, the outbox coalescing rules, the repositories, the SyncService
(success, 409 conflict, network error) and the pure domain rules; widget tests cover the login form and
the BudgetRing. The 10 documented test cases are in [TEST_CASES.md](TEST_CASES.md).

## Release build

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://YOUR-API-HOST/api
```

- Output: `build/app/outputs/flutter-apk/app-release.apk` (about 60 MB with all CPU types; add
  `--split-per-abi` for smaller per-device APKs).
- **Signing**: the release APK is signed with the **debug keys** (`android/app/build.gradle.kts`). This
  is fine for coursework and installs on any phone or emulator, but a Play Store release would need a
  private upload key.
- A deployed API must use **https://** (see the network security note above).

## Project documents

| File | Contents |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | Layers, architecture diagram, offline write and sync flow, sequence diagram with a conflict, local tables, routes |
| [PACKAGES.md](PACKAGES.md) | Every package, what it is used for and why |
| [TEST_CASES.md](TEST_CASES.md) | 10 test cases with expected and actual results |
| [DEV_LOG.md](DEV_LOG.md) | What was built in each phase, decisions, and problems with their fixes |

## Known limitations

- **No currency conversion**: expenses in another currency are listed but not added to the budget (the card
  says how many). Converting would need exchange rates, which aren't available offline.
- **Conflicts are resolved "server wins"** for the whole record, not field by field. The user is told and
  can re-apply their change.
- **No journal photos** (`photo_url` is always null) and no maps (stops have a text location).
- **Dark mode is not remembered** between launches (it follows the phone's setting at start-up).
- **Debug-signed release APK** (see above).
- Sync runs while the app is open; there is no background sync when the app is closed.
