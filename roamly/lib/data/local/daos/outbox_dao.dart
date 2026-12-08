// Database queries for the outbox (changes waiting to be sent).
// The merging rules themselves live in data/sync/outbox.dart (coalesceChanges()).

import 'dart:convert';

import 'package:drift/drift.dart';

import '../../sync/outbox.dart';
import '../app_database.dart';
import '../tables.dart';

part 'outbox_dao.g.dart';

@DriftAccessor(tables: [OutboxEntries])
class OutboxDao extends DatabaseAccessor<AppDatabase> with _$OutboxDaoMixin {
  OutboxDao(super.attachedDatabase);

  /// Queues a change, merging it with a change already waiting for the same
  /// record. Must be called INSIDE the repository's transaction, so the local
  /// write and the outbox entry are saved together (or not at all).
  ///
  /// Returns false when the two changes cancelled out (create + delete): the
  /// record never reached the server, so the caller removes the local row.
  Future<bool> enqueue({
    required EntityType entity,
    required String recordId,
    String? parentId,
    required OutboxOperation operation,
    required Map<String, dynamic> payload,
    int? baseVersion,
  }) async {
    // Entries being sent right now (inFlight) are never merged into, otherwise
    // the new edit would be lost when the request finishes.
    final queued =
        await (select(outboxEntries)
              ..where(
                (o) => o.recordId.equals(recordId) & o.inFlight.equals(false),
              )
              ..orderBy([(o) => OrderingTerm.desc(o.id)])
              ..limit(1))
            .getSingleOrNull();

    final incoming = QueuedChange(
      operation: operation,
      payload: payload,
      baseVersion: baseVersion,
    );

    if (queued == null) {
      await into(outboxEntries).insert(
        OutboxEntriesCompanion.insert(
          entity: entity,
          recordId: recordId,
          parentId: Value(parentId),
          operation: operation,
          payload: jsonEncode(payload),
          baseVersion: Value(baseVersion),
          createdAt: DateTime.now().toUtc(),
        ),
      );
      return true;
    }

    final result = coalesceChanges(
      QueuedChange(
        operation: queued.operation,
        payload: decodePayload(queued),
        baseVersion: queued.baseVersion,
      ),
      incoming,
    );

    if (result == null) {
      await remove(queued.id);
      return false;
    }

    // The merged change replaces the queued one. A new edit also clears an
    // earlier failure, so it is tried again.
    await (update(outboxEntries)..where((o) => o.id.equals(queued.id))).write(
      OutboxEntriesCompanion(
        operation: Value(result.operation),
        payload: Value(jsonEncode(result.payload)),
        baseVersion: Value(result.baseVersion),
        failed: const Value(false),
        lastError: const Value(null),
        attempts: const Value(0),
      ),
    );
    return true;
  }

  static Map<String, dynamic> decodePayload(OutboxEntry entry) =>
      Map<String, dynamic>.from(jsonDecode(entry.payload) as Map);

  /// Entries to push, oldest first (FIFO). Failed entries are skipped.
  Future<List<OutboxEntry>> readyToSend() =>
      (select(outboxEntries)
            ..where((o) => o.failed.equals(false))
            ..orderBy([(o) => OrderingTerm.asc(o.id)]))
          .get();

  Future<OutboxEntry?> findById(int id) =>
      (select(outboxEntries)..where((o) => o.id.equals(id))).getSingleOrNull();

  Future<void> setInFlight(int id, bool inFlight) =>
      (update(outboxEntries)..where((o) => o.id.equals(id))).write(
        OutboxEntriesCompanion(inFlight: Value(inFlight)),
      );

  /// After a crash an entry may be stuck "in flight"; release them all.
  Future<void> resetInFlight() =>
      update(outboxEntries)
          .write(const OutboxEntriesCompanion(inFlight: Value(false)));

  Future<void> remove(int id) =>
      (delete(outboxEntries)..where((o) => o.id.equals(id))).go();

  Future<void> removeAllForRecord(String recordId) =>
      (delete(outboxEntries)..where((o) => o.recordId.equals(recordId))).go();

  /// When a trip is deleted, its children's queued changes are not needed:
  /// the server deletes the children together with the trip.
  Future<void> removeChildrenOf(String tripId) => (delete(
    outboxEntries,
  )..where((o) => o.parentId.equals(tripId) & o.inFlight.equals(false))).go();

  /// The server rejected the change (e.g. validation): keep it, but stop
  /// sending it until the user edits the record or discards the change.
  Future<void> markFailed(int id, String message) =>
      (update(outboxEntries)..where((o) => o.id.equals(id))).write(
        OutboxEntriesCompanion(
          failed: const Value(true),
          inFlight: const Value(false),
          lastError: Value(message),
        ),
      );

  /// A temporary failure (offline, timeout, 5xx): count it and try later.
  Future<void> recordRetry(OutboxEntry entry, String message) =>
      (update(outboxEntries)..where((o) => o.id.equals(entry.id))).write(
        OutboxEntriesCompanion(
          attempts: Value(entry.attempts + 1),
          inFlight: const Value(false),
          lastError: Value(message),
        ),
      );

  /// After a successful push the server version went up. Any change still
  /// queued for the same record must be based on that NEW version.
  Future<void> rebase(String recordId, int newVersion) =>
      (update(outboxEntries)..where((o) => o.recordId.equals(recordId))).write(
        OutboxEntriesCompanion(baseVersion: Value(newVersion)),
      );

  Future<bool> hasQueued(String recordId) async {
    final row =
        await (select(outboxEntries)
              ..where((o) => o.recordId.equals(recordId))
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  /// Ids of all records with a change still waiting (pull must not overwrite them).
  Future<Set<String>> queuedRecordIds() async {
    final rows = await select(outboxEntries).get();
    return rows.map((o) => o.recordId).toSet();
  }

  Stream<int> watchPendingCount() => (select(
    outboxEntries,
  )..where((o) => o.failed.equals(false))).watch().map((rows) => rows.length);

  Stream<List<OutboxEntry>> watchFailed() =>
      (select(outboxEntries)
            ..where((o) => o.failed.equals(true))
            ..orderBy([(o) => OrderingTerm.asc(o.id)]))
          .watch();

  /// "Retry": give every failed change another chance.
  Future<void> clearFailed() => update(outboxEntries).write(
    const OutboxEntriesCompanion(failed: Value(false), lastError: Value(null)),
  );

  /// Trips that are queued to be deleted. Pulled children of these trips are
  /// ignored, so they don't reappear while the delete is waiting to be sent.
  Future<Set<String>> tripsBeingDeleted() async {
    final rows =
        await (select(outboxEntries)..where(
              (o) =>
                  o.entity.equalsValue(EntityType.trip) &
                  o.operation.equalsValue(OutboxOperation.delete),
            ))
            .get();
    return rows.map((o) => o.recordId).toSet();
  }

  Future<int> countAll() async => (await select(outboxEntries).get()).length;
}
