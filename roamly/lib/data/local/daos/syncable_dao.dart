// The operations the sync engine needs on ANY of the five data tables.
// Each DAO implements this, so SyncService can treat trips, stops, expenses,
// journal entries and packing items the same way (see AppDatabase.daoFor).

import '../../../domain/models/record_sync_status.dart';

abstract interface class SyncableDao {
  /// Inserts or replaces the local row with a record from the server
  /// (a push response, a conflict's `current` copy, or a pulled change).
  Future<void> saveFromServer(
    Map<String, dynamic> json, {
    RecordSyncStatus status = RecordSyncStatus.synced,
  });

  /// Removes the row for good (the server confirmed it is deleted).
  Future<void> deleteForever(String id);

  /// Updates only the version, keeping the local field values (used when
  /// another local change for the same record is still waiting to be sent).
  Future<void> setVersion(String id, int version);

  Future<void> setSyncStatus(String id, RecordSyncStatus status);

  /// A human-readable name for messages (trip title, stop title, ...).
  Future<String?> displayName(String id);
}
