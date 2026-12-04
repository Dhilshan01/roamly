# data/

The data layer. This is the **only** code allowed to talk to the outside world.

Coming in later lessons:
- `api/`: HTTP client (dio) for the roamly-backend Express API
- `local/`: local SQLite database (drift) for offline-first storage
- `repositories/`: classes such as `TripRepository` that view models call; they decide whether data comes from the local DB or the API
- `sync/`: pushes local changes to the server when back online
