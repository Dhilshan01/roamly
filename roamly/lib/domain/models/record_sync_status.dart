// The sync state of ONE local record (the `sync_status` column).
//
//   synced   – the local row matches the server
//   pending  – changed on this phone, waiting in the outbox to be sent
//   conflict – the server rejected our change because the record was edited
//              on another device; the server's copy was kept (shown with a
//              warning icon until the user dismisses the notice)
enum RecordSyncStatus { synced, pending, conflict }
