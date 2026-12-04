# Roamly API

REST backend for **Roamly**, an offline-first trip planner and travel journal built in Flutter
(CI6330 Mobile Application Development, Coursework 2).

**Stack:** Node.js 20+, Express 5, PostgreSQL, JWT auth, zod validation.

## Run locally

```bash
npm install
cp .env.example .env          # then set JWT_SECRET
docker compose up -d          # starts PostgreSQL on :5432 (or use your own Postgres)
npm run migrate               # creates the tables
npm run dev                   # http://localhost:4000
```

Check it's up: `GET http://localhost:4000/health`. `requests.http` has a ready-made request for every endpoint.

> **Android emulator:** `localhost` on the emulator is the emulator itself. Point the app at
> `http://10.0.2.2:4000/api` instead, or use the deployed URL.

## Deploy (Render, free tier)

1. Push this repo to GitHub.
2. On Render, create a **PostgreSQL** database and copy its *Internal Database URL*.
3. Create a **Web Service** from the repo (set **Root Directory** to `backend`):
   - Build command: `npm install`
   - Start command: `npm run migrate && npm start`
   - Environment variables: `DATABASE_URL`, `DB_SSL=true`, `JWT_SECRET`, `NODE_ENV=production`
4. Use `https://<your-service>.onrender.com/api` as the base URL in the Flutter app.

The free web service sleeps when idle, so the first request after a while can take about 30–50 seconds.
Open `/health` before a demo to wake it up.

## Project structure

```
src/
├── config/env.js            # loads and checks environment variables
├── db/pool.js               # PostgreSQL connection pool + type parsers
├── middleware/              # auth (JWT), validate (zod), error (uniform error responses)
├── modules/
│   ├── auth/                # register, login, me
│   ├── resources/           # generic CRUD: config, schemas, repository, router factory
│   ├── trips/               # trip dashboard summary
│   └── sync/                # GET /sync/changes
├── routes.js                # mounts everything under /api
├── app.js                   # Express app setup
└── server.js                # starts the HTTP server
db/migrations/               # SQL migrations, applied by scripts/migrate.js
```

Trips, stops, expenses, journal entries and packing items all behave the same way, so they share one
**repository** (SQL) and one **router factory** (HTTP). Each is described by an entry in
`resources.config.js`: the table, its zod schema, default sort order and searchable columns.

## Endpoints

All responses are `{ "data": ... }` on success or `{ "error": { "code", "message", "details?" } }` on failure.
Everything except `/auth/register` and `/auth/login` needs `Authorization: Bearer <token>`.

| Method | Endpoint | Description |
|---|---|---|
| POST | `/api/auth/register` | Create account → `{ user, token }` |
| POST | `/api/auth/login` | Log in → `{ user, token }` |
| GET | `/api/auth/me` | Current user |
| GET | `/api/trips?q=` | List trips (optional search on title/destination) |
| POST | `/api/trips` | Create trip |
| GET | `/api/trips/:id` | Get trip |
| PUT / PATCH | `/api/trips/:id` | Update trip (body must include `version`) |
| DELETE | `/api/trips/:id?version=` | Soft-delete trip and all its children |
| GET | `/api/trips/:id/summary` | Dashboard: budget spent/remaining by category, counts, packing progress |
| GET / POST | `/api/trips/:tripId/stops` | List / create itinerary stops |
| GET / PUT / PATCH / DELETE | `/api/stops/:id` | Read / update / delete a stop |
| GET / POST | `/api/trips/:tripId/expenses` | List / create expenses |
| GET / PUT / PATCH / DELETE | `/api/expenses/:id` | Read / update / delete an expense |
| GET / POST | `/api/trips/:tripId/journal` | List / create journal entries |
| GET / PUT / PATCH / DELETE | `/api/journal/:id` | Read / update / delete a journal entry |
| GET / POST | `/api/trips/:tripId/packing` | List / create packing items |
| GET / PUT / PATCH / DELETE | `/api/packing/:id` | Read / update / delete a packing item |
| GET | `/api/sync/changes?since=` | Everything changed since a timestamp, including deletions |

## How the API supports offline sync

| Mechanism | What it does |
|---|---|
| **Client-generated UUIDs** | The app creates the `id` itself, so a trip made offline keeps the same id once it reaches the server. |
| **Idempotent create** | If a `POST` with an existing id is retried (e.g. the response was lost), the server returns the existing record with `200` instead of creating a duplicate. |
| **Optimistic locking** | Every record has a `version`. An update must send the version it last saw. If the record changed since then, the server returns `409 VERSION_CONFLICT` with the server's `current` copy so the app can resolve it. |
| **Soft delete** | Deleting sets `deleted_at`, so other devices learn about it through sync. Deleting a trip also deletes its children. Repeating a delete is harmless. |
| **Change feed** | `GET /sync/changes?since=` returns every changed record and a `serverTime`. The app stores `serverTime` and sends it next time. The server's clock is used, so a wrong phone clock can't cause missed changes. |

## Error codes

| HTTP | Code | When |
|---|---|---|
| 400 | `VALIDATION_ERROR` | Body fails validation; `details` lists each field and its message |
| 400 | `CONSTRAINT_FAILED` | A database rule failed, e.g. end date before start date |
| 400 | `INVALID_FORMAT` | Malformed id or value |
| 401 | `UNAUTHORIZED` / `INVALID_TOKEN` / `TOKEN_EXPIRED` | Missing or bad JWT |
| 401 | `INVALID_CREDENTIALS` | Wrong email or password |
| 404 | `NOT_FOUND` / `TRIP_NOT_FOUND` | Record doesn't exist or belongs to another user |
| 409 | `EMAIL_TAKEN` | Registering an email that already exists |
| 409 | `VERSION_CONFLICT` | Stale update; `details.current` is the server copy |
| 500 | `INTERNAL_ERROR` | Unexpected server error (logged) |
