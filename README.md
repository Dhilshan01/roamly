# Roamly

An offline-first trip planner and travel journal.
CI6330 Mobile Application Development, Coursework 2.

| Folder | What it is |
|---|---|
| [`roamly/`](roamly/) | Flutter app (Android + iOS), MVVM + Riverpod + go_router. See [`roamly/ARCHITECTURE.md`](roamly/ARCHITECTURE.md). |
| [`backend/`](backend/) | REST API: Node.js, Express, PostgreSQL. See [`roamly/README.md`](roamly/README.md#running-the-backend) to run it. |

## Quick start

```bash
# API
cd backend && npm install && npm run dev

# App (in another terminal)
cd roamly && flutter pub get && flutter run
```
