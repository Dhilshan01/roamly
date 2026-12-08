# Test cases

Ten test cases covering validation, offline writes, sync (success, conflict, network failure), the
custom components and the main features. **Automated** cases run with `flutter test` (38 tests in
total, all passing). **Manual** cases were run on the Android emulator (API 36) against the local backend.

| Test ID | Scenario | Input | Expected | Actual | Status |
|---|---|---|---|---|---|
| TC01 | Login form validation (automated: `test/widgets/login_screen_test.dart`) | Tap **Log in** with both fields empty; then email `sam@` | "Email is required" and "Password is required"; then "Enter a valid email". The server is never called. | Both messages shown, then the email message; `verifyNever(repo.login)` passed. | Pass |
| TC02 | Wrong password (automated: `login_screen_test.dart`) | `sam@example.com` / `wrong-pass`; the server answers 401 | A red banner: "Email or password is incorrect"; the user stays on the login screen | Banner shown with the server's message; `login` called exactly once | Pass |
| TC03 | Create a trip while offline, then reconnect (manual, run by the developer after Phase 5) | Wi-Fi and mobile data off; create a trip with valid title, destination, dates and budget; turn the network back on | The trip appears at once with a "waiting to sync" icon and the badge shows Offline; after reconnecting it syncs by itself, with no action from the user | Behaved as expected (offline test passed) | Pass |
| TC04 | Outbox coalescing (automated: `test/data/outbox_test.dart`) | Create a record, then edit it twice before any sync | ONE outbox entry: a create with the latest fields. Create then delete leaves the outbox empty. | One create entry with the merged fields; empty outbox after create + delete | Pass |
| TC05 | Version conflict, 409 (automated: `test/data/sync_service_test.dart`; also checked against the real backend) | Local edit of a trip based on version 2; the server already has version 3 from another device | Server wins: the local row is replaced by the server copy, the queued change is removed, a conflict notice is saved | Server title kept, outbox empty, one notice; same result in the real-backend run | Pass |
| TC06 | Network error during sync (automated: `sync_service_test.dart`) | The API throws a network error while pushing | The change stays in the outbox (attempts + 1, not in flight), status becomes offline with a friendly message, and no pull is attempted | Entry kept with `attempts = 1`, `isOnline = false`, message "Can't reach the server…", `changes()` never called | Pass |
| TC07 | Add an expense and see the budget (manual) | Trip budget LKR 60,000; add LKR 2,500, Transport, linked to "Temple of the Tooth", note "Tuk-tuk to the temple" | Expenses tab: LKR 2,500 of 60,000, "57,500 left", a Transport bar, the expense under "Thu, 24 Dec" with the stop name; dashboard ring at 4% | All shown as expected; the trip card says "4% of LKR 60,000 used" | Pass |
| TC08 | Tick a packing item (PATCH) (manual) | "Passport" in Documents; tap it | Ticked, progress 50% → 100%, a PATCH with only `is_packed` is sent, and the item stays in Documents | **First run failed**: after syncing, the item moved to "Other" (backend bug: zod 4 applies defaults inside `.partial()`). After the backend fix: ticked, synced, still in Documents | Pass (after fix) |
| TC09 | BudgetRing thresholds (automated: `test/widgets/budget_ring_test.dart`) | Fractions 0.74, 0.75, 1.0 and 1.25 | Teal below 75%, amber from 75%, red from 100%; animates from 0; label "125 percent of the budget spent" when over | Colours and labels as expected; the tween runs from 0 to the value | Pass |
| TC10 | Offline banner and Profile sync section (manual) | Turn Wi-Fi and mobile data off, open Profile | A dark "You're offline…" banner; Profile shows Connection: Offline, last synced, waiting / failed counts and Sync now | Banner shown on every tab; Profile showed "Offline", "just now", 0 / 0 | Pass |

## Other things checked by hand

- Itinerary: a stop added on Day 1 at 09:00 appears on the timeline with the **Next** badge; deleting it from
  the edit form closes the form and shows a snackbar.
- Journal: an entry with mood "Amazing", linked to a stop, shows newest first with the date, time, mood chip
  and stop name.
- Packing: quick add keeps the keyboard open for the next item; long-press opens the edit sheet; moving an
  item to another category regroups the list.
- Dark mode and landscape (navigation rail) layouts.
- The release APK installs, keeps the session and syncs.
