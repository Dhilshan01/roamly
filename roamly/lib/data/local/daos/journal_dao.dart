// Database queries for journal entries.

import 'package:drift/drift.dart';

import '../../../domain/models/journal_entry.dart';
import '../../../domain/models/record_sync_status.dart';
import '../app_database.dart';
import '../tables.dart';
import 'syncable_dao.dart';

part 'journal_dao.g.dart';

@DriftAccessor(tables: [JournalEntries])
class JournalDao extends DatabaseAccessor<AppDatabase>
    with _$JournalDaoMixin
    implements SyncableDao {
  JournalDao(super.attachedDatabase);

  /// Newest first.
  Stream<List<JournalEntry>> watchForTrip(String tripId) =>
      (select(journalEntries)
            ..where((j) => j.tripId.equals(tripId) & j.deletedAt.isNull())
            ..orderBy([(j) => OrderingTerm.desc(j.entryDate)]))
          .watch();

  Stream<List<JournalEntry>> watchAll() =>
      (select(journalEntries)..where((j) => j.deletedAt.isNull())).watch();

  Future<JournalEntry?> findById(String id) =>
      (select(journalEntries)..where((j) => j.id.equals(id))).getSingleOrNull();

  Future<void> upsert(JournalEntry entry) =>
      into(journalEntries).insertOnConflictUpdate(entry.toInsertable());

  @override
  Future<void> saveFromServer(
    Map<String, dynamic> json, {
    RecordSyncStatus status = RecordSyncStatus.synced,
  }) => upsert(JournalEntry.fromJson(json).copyWith(syncStatus: status));

  @override
  Future<void> deleteForever(String id) =>
      (delete(journalEntries)..where((j) => j.id.equals(id))).go();

  @override
  Future<void> setVersion(String id, int version) =>
      (update(journalEntries)..where((j) => j.id.equals(id))).write(
        JournalEntriesCompanion(version: Value(version)),
      );

  @override
  Future<void> setSyncStatus(String id, RecordSyncStatus status) =>
      (update(journalEntries)..where((j) => j.id.equals(id))).write(
        JournalEntriesCompanion(syncStatus: Value(status)),
      );

  @override
  Future<String?> displayName(String id) async {
    final body = (await findById(id))?.body;
    if (body == null) return null;
    return body.length > 30 ? '${body.substring(0, 30)}…' : body;
  }
}
