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

## Phase 2: Domain models and the local drift database

**Decisions**
- **Domain models ARE the drift rows** (`@UseRowClass(Trip, generateInsertable: true)`). drift reads rows
  straight into `Trip`, `Stop`, ... so there is no second "TripRow" class to map by hand. The models stay
  plain Dart (no drift imports); only `data/local/tables.dart` knows about drift.
- **Calendar dates are stored as `YYYY-MM-DD` text** through a `DateOnlyConverter`, the same as the server's
  `DATE` columns. A trip on 24 Dec can then never move to 23 Dec because of a timezone, and the text still
  sorts correctly. `Dates.daysBetween` uses UTC so a daylight-saving day (23 hours) isn't counted as 0 days.
- **Timestamps as ISO text** (`store_date_time_values_as_text` in `build.yaml`), so the database is readable
  in a DB inspector during the demo.
- **Shared sync columns** (`version`, `created_at`, `updated_at`, `deleted_at`, `sync_status`) come from a
  drift table mixin `SyncColumns`, so all five tables are guaranteed to have them.
- **`SyncableDao` interface**: every DAO implements the same five operations the sync engine needs
  (`saveFromServer`, `deleteForever`, `setVersion`, ...). `AppDatabase.daoFor(entity)` returns the right
  one, so the sync engine has no `if trip ... else if stop ...` chains.
- **Outbox design**: auto-increment id = FIFO order; `parentId` (the trip of a child record, needed for its
  POST URL); `baseVersion`; `attempts`/`lastError`; `failed` (rejected by the server and kept for the user);
  `inFlight` (being sent right now, see below).
- **Coalescing is a pure function** (`coalesceChanges` in `data/sync/outbox.dart`), so it can be unit-tested
  without a database. `OutboxDao.enqueue` applies it.
- **The in-flight race**: if the user edits a record WHILE its update is being sent, merging the new edit
  into that same entry would lose it (the entry is deleted when the request succeeds). Entries are marked
  `inFlight` before sending and are never merged into; the new edit gets its own entry, and its
  `baseVersion` is moved to the server's new version after the first request succeeds (`rebase`).

**Problems and fixes**
- *Generated `part` files use the imports of their library*: `app_database.g.dart` failed with "Trip isn't a
  type" until the domain models were imported in `app_database.dart` itself.
- *Name clash*: drift exports a SQL `coalesce()` function, which hid my outbox `coalesce()`; renamed to
  `coalesceChanges()`.
- *Column called `text`*: a drift table already has a `text()` method, so the journal column is `body` in
  Dart and `.named('text')` in SQL. It is still sent to the API as `"text"`.
- *`build_runner` 2.17* removed `--delete-conflicting-outputs` (it only warns now), so the command is
  just `dart run build_runner build`.
- *sqlite3 3.x* ships SQLite through Dart build hooks, so `NativeDatabase.memory()` works in `flutter test`
  on Windows with no DLL to install.

## Phase 3: Offline-first repositories

**Decisions**
- **One write rule, in one place**: `LocalFirstRepository.saveAndQueue()` writes the local row and adds the
  outbox entry in ONE drift transaction, then calls `onLocalChange` (which schedules a sync). A crash can
  never leave a saved change that isn't queued, or a queued change that isn't saved.
- **Updates take the version from the database**, not from the object the form edited: a sync may have
  raised the version while the form was open, and using a stale version would cause a false conflict.
- **Deleting a trip**: the trip and its children are soft-deleted locally, but only the TRIP's delete is
  queued, and the children's queued changes are removed: the server soft-deletes the children itself.
  If the trip was never synced (create + delete cancel out), the rows are removed for good.
- **Packing toggle is a PATCH** with only `is_packed`, so the app uses PATCH as well as PUT. A later full
  edit turns the queued patch into an update (see the coalescing table).
- **Logout empties the local database** (`AppDatabase.clearAllData`). An expired session only drops the
  token and keeps the data; if a *different* user then logs in, their data is wiped first
  (`AuthRepository._startSession`), so one user never sees another user's trips.
- `onLocalChangeProvider` is a provider so tests (and phase 4) can plug in what happens after a write.

## Phase 4: Sync engine

**Decisions**
- **`SyncService` is a plain Dart class** (no Flutter, no Riverpod inside), built by `syncServiceProvider`.
  It receives the database, a `ResourceApi Function(EntityType)` and the `SyncApi`, so tests pass mocks
  (mocktail) and an in-memory database.
- **One `ResourceApi` class used for all five resources**: the backend serves trips, stops, expenses,
  journal and packing through ONE generic router (`createResourceRouters`), so the app mirrors it with one
  small class created per resource (`resourceApiProvider(EntityType.trip)`, ...).
- **Push → pull order**: local changes go up first, so the pull can't overwrite them. The pull also skips
  any record that still has an outbox entry (local unsynced changes win until pushed), and children of
  trips queued for deletion.
- **Error handling per entry** (`_onPushFailed`): 409 VERSION_CONFLICT → server copy wins, local row marked
  `conflict`, a notice is saved; 404 → drop the change and the local row; 400 and other 4xx → mark the
  entry `failed` and skip that record (and its children) for the rest of the run, but keep pushing
  unrelated records; network/timeout/5xx/401 → stop the whole run.
- **A 409 for an already-deleted record**: the backend answers an update on a soft-deleted row with
  VERSION_CONFLICT whose `current` has `deleted_at` set (it is found with `includeDeleted`). The engine
  treats that as "deleted on another device" and removes the record locally.
- **Rejected trip delete**: if deleting a trip conflicts, the trip comes back from `current` but its
  children were soft-deleted locally, so the next pull ignores `since` and re-downloads everything.
- **Backoff**: 5 s, 10 s, 20 s ... up to 5 minutes after network failures; reset on success. A
  connectivity_plus "network is back" event cancels the wait and syncs immediately. connectivity_plus is
  only a hint; `isOnline` is set by whether real requests succeed.
- **Lock**: a `_running` flag. A sync requested while one runs sets `_runAgain`, so changes made during a
  sync are never forgotten.
- **Debounce**: every local write calls `scheduleSync()`, which restarts a 2-second timer, so a burst of
  edits leads to one sync.
- **Start/stop**: `AuthNotifier` starts the engine after login and on start-up with a saved session, and
  stops it on logout/expiry. It is stopped BEFORE the database is cleared, so a sync in progress can't
  write rows back into a wiped database.
- **SyncStatus**: `syncStatusProvider` combines the engine's live state (online, syncing, last error, last
  sync time) with database streams (pending count, failed changes, conflict notices). It is the view model
  for the badge and the details panel, which never call the engine directly.
- **Failed changes can be retried or discarded.** Discarding a failed create deletes the local record;
  discarding an update/delete triggers a full re-download, so the record returns to the server's version.

## Phase 5: Trips list, trip form, trip detail

**Decisions**
- **Budget maths is pure Dart** (`domain/budget.dart`, `BudgetSummary.of(trip, expenses)`), with the same rule as
  the backend summary (only the trip's currency counts). It is used by the trips list, and later by the
  expenses tab and the dashboard, all from the LOCAL database, so it works offline.
- **The list is a derived provider**: `visibleTripsProvider` combines the trips stream, the expenses stream
  and the search/filter state of `TripsViewModel`. Typing in the search box never touches the database.
- **Forms open full screen** (`parentNavigatorKey: _rootNavigatorKey`), above the bottom bar.
  `/trips/new` is declared before `/trips/:tripId` so "new" isn't read as an id.
- **`FormViewModel` base class**: all forms share `SaveState` (isSaving, errorMessage) and `runSave()`, which
  ignores double taps and turns an `AppException` into a message under the form.
- **`DateField`/`TimeField` are `FormField`s**, so date rules (end ≥ start) are validated with the rest of
  the form and shown under the field, like text errors.
- **Delete is available by swipe AND from a menu**, because swiping is invisible to screen readers.

**Problems and fixes**
- *Testing against the real backend found a bug the mocked tests could not*: after a 409 conflict, the pull
  in the same sync downloaded the record again (it had just changed on the server) and reset its
  `conflict` mark to `synced`, so the warning icon disappeared. Fix: `SyncService` remembers the records that
  conflicted in the current run (`_conflictedThisRun`) and the pull keeps their `conflict` status.
- *The same end-to-end run confirmed the payload formats are accepted by the zod schemas*: client UUIDs on
  POST, `null` for cleared optional fields, `entry_date` as UTC ISO-8601 with `Z`, PATCH with only
  `is_packed` + `version`, and the deletion of a trip reaching a second "device" with its children.
- *Date pickers left the keyboard open* on the previous text field; the pickers now unfocus first.
- *RefreshIndicator* needs a scrollable child even when the list is empty, so the empty state sits in an
  always-scrollable ListView.

## Phase 6: Itinerary tab, ItineraryTimeline, stop form

**Decisions**
- **Itinerary rules in pure Dart** (`domain/itinerary.dart`): the date of each day, grouping into
  Day 1…N (empty days included so each gets an "Add stop" button), and the NOW/NEXT highlight. They are
  unit-tested (`test/domain/itinerary_test.dart`) without any widgets.
- **Highlight rule**: NOW = the latest timed stop that has already started today; otherwise NEXT = the first
  stop that hasn't started. A stop without a time counts as the start of its day.
- **`ItineraryTimeline` is generic**: it takes `TimelineItem(time, child, highlighted)`, so it knows
  nothing about stops and could show any timed list. The dot and line are drawn by a `CustomPainter`;
  `IntrinsicHeight` makes each painted column exactly as tall as its card, so the line joins up with
  no gaps. Stops without a time get a hollow dot.
- **A shortened trip** keeps stops on days after the new end date visible (shown as "after the trip
  ends"), and the stop form still offers their day, so no data is hidden.

**Problems and fixes**
- *Deleting from an edit form left the form open*: the database stream updates as soon as the stop is
  deleted, the screen swaps the form for "no longer exists", and the form's `mounted` check failed before
  `pop()`. Fix: get the `GoRouter` and `ScaffoldMessenger` BEFORE the delete and use them afterwards.

## Phase 7: Expenses tab and expense form

**Decisions**
- **Budget maths stays in `domain/budget.dart`** (from Phase 5). The tab only shows it: spent vs budget
  with a bar that turns amber at 75% and red at 100%, the remaining (or over-budget) amount, and one
  horizontal bar per category.
- **Other currencies are not converted.** There is no exchange-rate source offline, so only expenses in the
  trip's currency count towards the budget; the card says how many are left out, and the form warns
  when a different currency is picked.
- **One place for category looks** (`shared/category_styles.dart`): each expense category has an icon and
  a colour, used by the list, the chips in the form and the breakdown bars, so they always match.
- **Grouped by date, newest first**, with each day's total in the header. Swipe left to delete (with a
  confirm dialog), tap to edit.
- **Date range in the form**: 30 days before the trip to 30 days after it (e.g. a hotel paid in advance).
  A new expense defaults to today during the trip, otherwise the first day.
- **Linked stop is optional**; if the linked stop was deleted the form simply shows "None".

## Phase 8: Journal tab and journal form

**Decisions**
- **Newest first** (the DAO sorts by `entry_date` descending). A row of mood chips filters the list
  (tap the selected mood again to go back to "All"); the filter is screen state, not saved anywhere.
- **The entry date is set when the entry is written** (by the repository, as "now" in UTC) and is kept
  when the entry is edited, so editing an old entry does not move it to the top.
- **Mood is optional** and can be cleared by tapping the selected chip. Text max 5000 characters,
  matching the backend's `journalSchema`.
- **No photos**: the spec allows it and it keeps sync simple; `photo_url` is always sent as `null`.

**Checked on the emulator**: added an expense (Transport, linked to a stop) and a journal entry
(Amazing, linked to the same stop); both synced and the budget card updated straight away.

**Problems and fixes**
- *Expense category chips*: a selected `ChoiceChip` draws its tick over the avatar icon, so the
  category icon vanished. Fixed with `showCheckmark: false` (the highlighted chip is enough).

## Phase 9: Packing tab

**Decisions**
- **Tap to tick is a PATCH** with only `is_packed` (and `version`), as the spec asks. Renaming or
  moving an item to another category is a normal PUT. Both go through the outbox like every other write,
  so ticking items works offline.
- **Quick add**: a text field with a category button next to it. Enter adds the item and keeps the
  keyboard open, so a whole list can be typed quickly.
- **Long-press opens an edit sheet** (name, category, delete); **swipe left deletes** (with a confirm
  dialog). Both are listed in the empty state so the gestures can be found.
- **Progress and grouping are pure Dart** (`domain/packing.dart`, tested in `test/domain/packing_test.dart`).
  Groups follow the category order (clothes, toiletries, …), and empty categories are hidden.
- The **view model** (`PackingViewModel`) reuses the `FormViewModel` base; errors from any action are
  shown once as a snackbar via `ref.listen`. Ticking is disabled while a change is saving, so a double tap
  can't toggle twice.

**Problems and fixes**
- **Backend bug (fixed with permission)**: ticking an item moved it to "Other". The backend builds its
  update schema with `schema.partial()`, and in **zod 4 a `.default()` still applies inside `.partial()`**,
  so `PATCH { is_packed }` was saved as `{ is_packed, category: 'other' }`. A partial trip or expense update
  would also have reset `currency` to LKR. Fix in `backend/src/modules/resources/resource.router.js`: the
  update schema is built from the fields with their defaults removed, so unsent fields stay unchanged.
  Checked with real requests (packing PATCH keeps the category, trip PATCH keeps the currency, invalid
  values still give 400) and on the emulator. Committed on its own as a `fix(backend)` commit.
- *Keyboard came back after closing the edit sheet*: Flutter returns the focus to the quick-add field
  when a route closes. The tab now unfocuses before opening a sheet or dialog.
- *The edit sheet sat above the bottom navigation bar*: it opened on the tab's navigator; it now uses
  `useRootNavigator: true`.

## Phase 10: Dashboard, BudgetRing and the Profile sync section

**Decisions**
- **All dashboard numbers are computed locally** in `domain/dashboard.dart` (`DashboardData.compute`).
  `dashboardProvider` combines five database streams (trips, stops, expenses, journal, packing), so the
  dashboard updates itself after any edit or sync, and works offline. Unit-tested in
  `test/domain/dashboard_test.dart`.
- **Featured trip**: a trip happening now wins ("Day 2 of 5"); otherwise the next upcoming trip with a
  countdown ("16 days to go"). Its budget (BudgetRing) and packing progress are shown.
- **Next stops** are the next 3 across all trips. A stop without a time counts as "all day", so it stays
  in the list for the whole of its day.
- **BudgetRing** (`shared/widgets/budget_ring.dart`) is a `CustomPainter`: a grey track and a round-capped
  arc from the top, animated with `TweenAnimationBuilder` (so it animates from its old value to the new
  one). The colour is worked out from the *animated* value, so the ring turns amber and then red as it
  fills. `BudgetRing.colorFor()` is the single colour rule; the trip card and the expenses card now use it
  too (this replaced two copies of the same if/else).
- **OfflineBanner** (`shared/widgets/offline_banner.dart`): a dark strip with the number of changes
  waiting, shown only while offline (it collapses to nothing when online). It is a `liveRegion`, so
  screen readers announce it. It is on the Dashboard and Profile now; Phase 11 adds it everywhere else.
- **Profile sync section** reuses `SyncDetailsPanel` (the same panel as the badge's bottom sheet):
  connection, last synced, waiting / failed counts, failed items with their error (Retry / Discard),
  and Sync now.
- **Pull to refresh** on the dashboard runs a sync.
- **Responsive**: two columns at 840 px and wider; the quick stats go from 2 to 4 per row at 560 px.

**Checked on the emulator**: the dashboard showed the Kandy trip (16 days to go), the ring at 4%,
the stats (1 trip, 1 upcoming stop, 1 entry, 2/2 packed) and the next stop. With Wi-Fi and mobile data
turned off, the offline banner appeared and Profile showed "Offline".

## Phase 11: Polish

**Changes**
- **App name**: the Android label (`AndroidManifest.xml`) and the iOS `CFBundleName` are now "Roamly".
- **Offline banner on every tab**: `OfflineBanner` moved into `AppShell` (under the content, above the
  navigation bar), so it is added in one place instead of on each screen.
- **Responsive navigation**: `AppShell` shows a bottom `NavigationBar` on phones and a `NavigationRail` on
  the left from 840 px (tablets, landscape). Lists and forms were already limited to a readable width
  (720 / 600 px) and centred; the Profile list now is too.
- **Consistent save buttons**: a shared `SaveButton` (tick icon, or a spinner while saving, disabled so it
  can't be pressed twice) replaces four slightly different copies in the trip, stop, expense and journal
  forms.
- **Sync feedback wherever you are**: `AppShell` listens to the sync status and shows a snackbar with a
  "Details" button when a conflict notice or a rejected change appears. Before, these were only visible
  in the sync sheet / Profile. `select()` is used so the listener only fires when those counts go up.
- **Checked**: every icon-only button has a `tooltip` (which is also its accessibility label); every
  list and form uses `AsyncValueView` (same loading spinner and error view) and an `EmptyState` when
  empty; BudgetRing, quick stats and the offline banner have screen-reader labels.

**Checked on the emulator**: landscape shows the navigation rail; dark mode checked on the expenses tab
(category colours and the budget bar stay readable).

## Phase 12: Tests

38 tests, all passing (`flutter test`). Most were written alongside the feature they cover; this phase
added the two widget tests.

| File | What it proves |
|---|---|
| `test/core/validators_test.dart` | Form rules match the backend (required, trimmed lengths, email, numbers, dates, `combine`). |
| `test/data/outbox_test.dart` | Coalescing rules (create+update, update+update keeps the first base version, create+delete cancel out, …) and that an in-flight entry is never merged into. |
| `test/data/repositories_test.dart` | A write saves the row as *pending* and its outbox entry in one go; edits are based on the right version. |
| `test/data/sync_service_test.dart` | SyncService against a mocked API: **success** (POST with our id, row becomes synced), **409** (server copy wins, notice saved), **network error** (change stays queued, status offline). |
| `test/domain/itinerary_test.dart`, `packing_test.dart`, `dashboard_test.dart` | Pure-Dart rules: days, NOW/NEXT, packing progress and grouping, featured trip and next stops. |
| `test/widgets/login_screen_test.dart` | **Login form**: empty / invalid input shows the errors and never calls the server; a 401 shows "Email or password is incorrect". The `AuthRepository` is a mocktail mock. |
| `test/widgets/budget_ring_test.dart` | **BudgetRing**: the colour rule (75 % amber, 100 % red), the animation from 0 to the value, and the screen-reader label (also over 100 %). |

**Problems and fixes**
- My first login test expected "Enter a valid email address"; the validator's message is
  "Enter a valid email". The test now uses the real message.

## Phase 13: Release build

- `flutter build apk --release --dart-define=API_BASE_URL=http://10.0.2.2:4000/api` builds
  `app-release.apk` (60.5 MB, with all three CPU types; `--split-per-abi` would make ~20 MB APKs instead).
- **Debug signing on purpose**: `build.gradle.kts` signs the release build with the debug keys, so the APK
  installs anywhere without a private keystore. The README says so. The template's TODO comment was
  replaced with this explanation.
- Things set up in Phase 1 that a release build needs, checked again: the `INTERNET` permission is in the
  MAIN manifest (the debug one doesn't apply to release builds), and `network_security_config.xml` allows
  plain HTTP only for the emulator/localhost hosts.
- **Checked on the emulator**: the release APK installed over the debug one (same keys), opened
  without logging in again (the session was kept), and synced with the local API.

## Phase 14: Documentation

- **README.md**: features per screen, how to run the backend and the app, `API_BASE_URL`, tests, the
  release build (with the debug-signing note) and known limitations.
- **ARCHITECTURE.md**: rewritten from the Phase 1 version. It has a Mermaid architecture diagram, the
  layer rules, the offline write path and coalescing table, the sync rules, a Mermaid **sequence diagram**
  (offline edit → reconnect → push with a 409 conflict → pull), a table of every local table and its
  fields, and the routes.
- **PACKAGES.md**: each package, its version, what it does here and why it was chosen; also what was
  considered and left out.
- **TEST_CASES.md**: 10 cases (Test ID | Scenario | Input | Expected | Actual | Status). TC08 records that
  the packing PATCH test failed at first and passed after the backend fix.
- The root `README.md` linked to `backend/README.md`, which no longer exists; it now points to the
  "Running the backend" section of `roamly/README.md`.

## Packages added beyond the brief

- **`material_ui`** (Phase 1): in Flutter 3.50 the Material widgets are a separate package, so every
  screen imports `package:material_ui/material_ui.dart`. Without it there are no Material widgets.
- No other packages were added.

## After Phase 14: online database on Supabase

- The lecturer asked for an online database as well as the offline one. The backend already used
  PostgreSQL, so the online database is now a **hosted PostgreSQL on Supabase**. Only `backend/.env`
  changed (`DATABASE_URL` = Session pooler string, `DB_SSL=true`); no code changed.
- Supabase is used **only as the database**. Its own auth and API would have replaced the Express backend
  and the sync protocol, so they are not used.
- The **Session pooler** connection string is used because the direct one is IPv6-only.
- `npm run migrate` created the tables on Supabase. The developer's account and demo trip were copied
  from the local Docker database (same ids and versions, one transaction), so the app kept working without
  logging in again. Test accounts were not copied.
- **Checked**: register / create / PATCH / sync / delete through the API on Supabase, then a packing item
  added on the emulator synced and appeared in the Supabase table.
