// JournalRepository: journal entries of a trip. Same pattern as TripRepository.

import '../../core/errors/app_exception.dart';
import '../../domain/models/journal_entry.dart';
import '../../domain/models/record_sync_status.dart';
import '../sync/outbox.dart';
import 'local_first_repository.dart';

class JournalRepository extends LocalFirstRepository {
  JournalRepository(super.db, {required super.onLocalChange});

  Stream<List<JournalEntry>> watchEntries(String tripId) =>
      db.journalDao.watchForTrip(tripId);

  Stream<List<JournalEntry>> watchAllEntries() => db.journalDao.watchAll();

  Future<JournalEntry> createEntry({
    required String tripId,
    required String body,
    Mood? mood,
    String? stopId,
  }) async {
    final time = now();
    final entry = JournalEntry(
      id: newId(),
      tripId: tripId,
      stopId: stopId,
      body: body.trim(),
      mood: mood,
      entryDate: time,
      version: 1,
      createdAt: time,
      updatedAt: time,
      syncStatus: RecordSyncStatus.pending,
    );
    await saveAndQueue(
      writeLocal: () => db.journalDao.upsert(entry),
      entity: EntityType.journal,
      recordId: entry.id,
      parentId: tripId,
      operation: OutboxOperation.create,
      payload: entry.toJson(),
    );
    return entry;
  }

  Future<void> updateEntry(JournalEntry edited) async {
    final current = await db.journalDao.findById(edited.id);
    if (current == null || current.deletedAt != null) {
      throw const AppException(
        AppErrorType.notFound,
        'This journal entry no longer exists.',
      );
    }
    final entry = edited.copyWith(
      version: current.version,
      updatedAt: now(),
      syncStatus: RecordSyncStatus.pending,
    );
    await saveAndQueue(
      writeLocal: () => db.journalDao.upsert(entry),
      entity: EntityType.journal,
      recordId: entry.id,
      parentId: entry.tripId,
      operation: OutboxOperation.update,
      payload: entry.toJson(),
      baseVersion: current.version,
    );
  }

  Future<void> deleteEntry(String id) async {
    final current = await db.journalDao.findById(id);
    if (current == null) return;
    await saveAndQueue(
      writeLocal: () => db.journalDao.upsert(
        current.copyWith(
          deletedAt: () => now(),
          syncStatus: RecordSyncStatus.pending,
        ),
      ),
      entity: EntityType.journal,
      recordId: id,
      parentId: current.tripId,
      operation: OutboxOperation.delete,
      baseVersion: current.version,
      onCancelledOut: () => db.journalDao.deleteForever(id),
    );
  }
}
