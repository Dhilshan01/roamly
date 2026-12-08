// The OUTBOX is a local table of changes that still have to be sent to the
// server. Every local create/update/delete adds (or merges into) an entry in
// the same database transaction as the change itself, so a change can never
// be saved without also being queued.
//
// This file holds the outbox's vocabulary (which entity, which operation) and
// the COALESCING rules, written as a pure function so they are easy to test.

/// The five syncable entities. [apiName] is the key used by the backend
/// (in URLs and in GET /sync/changes).
enum EntityType {
  trip('trips', 'trip'),
  stop('stops', 'stop'),
  expense('expenses', 'expense'),
  journal('journal', 'journal entry'),
  packing('packing', 'packing item');

  const EntityType(this.apiName, this.label);
  final String apiName;
  final String label; // for messages, e.g. "This trip was changed..."
}

/// What a queued change does on the server.
///   create -> POST   `/trips` or `/trips/:tripId/{entity}` (with our own id)
///   update -> PUT    `/{entity}/:id` (all writable fields + version)
///   patch  -> PATCH  `/{entity}/:id` (only some fields + version)
///   delete -> DELETE `/{entity}/:id?version=`
enum OutboxOperation { create, update, patch, delete }

/// One queued change, as far as coalescing is concerned.
class QueuedChange {
  const QueuedChange({
    required this.operation,
    required this.payload,
    this.baseVersion,
  });

  final OutboxOperation operation;
  final Map<String, dynamic> payload;

  /// The server version this change was based on (null for creates).
  final int? baseVersion;
}

/// Combines a change that is already queued for a record with a NEW change to
/// the same record, so the server only receives what it needs.
///
/// Returns the single change that replaces both, or null when they cancel
/// out. Why: if we sent two updates, the first would raise the server version
/// and the second (still carrying the old version) would cause a FALSE
/// version conflict.
///
///   create + update/patch -> one create with the merged fields
///   create + delete       -> nothing (the server never needs to know)
///   update + update/patch -> one update with merged fields, ORIGINAL baseVersion
///   patch  + patch        -> one patch with merged fields
///   patch  + update       -> one update
///   update/patch + delete -> one delete (original baseVersion)
///   delete + anything     -> the delete (the record is already gone)
QueuedChange? coalesceChanges(QueuedChange queued, QueuedChange incoming) {
  final merged = {...queued.payload, ...incoming.payload};

  switch ((queued.operation, incoming.operation)) {
    case (OutboxOperation.create, OutboxOperation.delete):
      return null;

    case (OutboxOperation.create, _):
      return QueuedChange(operation: OutboxOperation.create, payload: merged);

    case (OutboxOperation.delete, _):
      return queued;

    case (_, OutboxOperation.delete):
      return QueuedChange(
        operation: OutboxOperation.delete,
        payload: const {},
        baseVersion: queued.baseVersion,
      );

    case (OutboxOperation.patch, OutboxOperation.patch):
      return QueuedChange(
        operation: OutboxOperation.patch,
        payload: merged,
        baseVersion: queued.baseVersion,
      );

    default: // update+update, update+patch, patch+update
      return QueuedChange(
        operation: OutboxOperation.update,
        payload: merged,
        baseVersion: queued.baseVersion,
      );
  }
}
