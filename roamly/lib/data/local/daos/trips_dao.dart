// Database queries for trips. Only repositories and the sync engine use DAOs.

import 'package:drift/drift.dart';

import '../../../domain/models/record_sync_status.dart';
import '../../../domain/models/trip.dart';
import '../app_database.dart';
import '../tables.dart';
import 'syncable_dao.dart';

part 'trips_dao.g.dart';

@DriftAccessor(tables: [Trips, Stops, Expenses, JournalEntries, PackingItems])
class TripsDao extends DatabaseAccessor<AppDatabase>
    with _$TripsDaoMixin
    implements SyncableDao {
  TripsDao(super.attachedDatabase);

  /// All trips that are not deleted, soonest first. watch() returns a Stream
  /// that emits again whenever the trips table changes, so the UI is always
  /// up to date (online or offline).
  Stream<List<Trip>> watchAll() =>
      (select(trips)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.startDate)]))
          .watch();

  Stream<Trip?> watchById(String id) =>
      (select(trips)..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
          .watchSingleOrNull();

  Future<Trip?> findById(String id) =>
      (select(trips)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<void> upsert(Trip trip) =>
      into(trips).insertOnConflictUpdate(trip.toInsertable());

  /// Soft-deletes a trip AND its children, like the server does.
  Future<void> softDeleteWithChildren(String tripId, DateTime now) async {
    await (update(trips)..where((t) => t.id.equals(tripId))).write(
      TripsCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        syncStatus: const Value(RecordSyncStatus.pending),
      ),
    );
    await (update(stops)..where((s) => s.tripId.equals(tripId))).write(
      StopsCompanion(deletedAt: Value(now)),
    );
    await (update(expenses)..where((e) => e.tripId.equals(tripId))).write(
      ExpensesCompanion(deletedAt: Value(now)),
    );
    await (update(journalEntries)..where((j) => j.tripId.equals(tripId)))
        .write(JournalEntriesCompanion(deletedAt: Value(now)));
    await (update(packingItems)..where((p) => p.tripId.equals(tripId))).write(
      PackingItemsCompanion(deletedAt: Value(now)),
    );
  }

  // ---- SyncableDao ----

  @override
  Future<void> saveFromServer(
    Map<String, dynamic> json, {
    RecordSyncStatus status = RecordSyncStatus.synced,
  }) => upsert(Trip.fromJson(json).copyWith(syncStatus: status));

  /// Deleting a trip for good also removes its children from this phone.
  @override
  Future<void> deleteForever(String id) async {
    await (delete(stops)..where((s) => s.tripId.equals(id))).go();
    await (delete(expenses)..where((e) => e.tripId.equals(id))).go();
    await (delete(journalEntries)..where((j) => j.tripId.equals(id))).go();
    await (delete(packingItems)..where((p) => p.tripId.equals(id))).go();
    await (delete(trips)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<void> setVersion(String id, int version) =>
      (update(trips)..where((t) => t.id.equals(id))).write(
        TripsCompanion(version: Value(version)),
      );

  @override
  Future<void> setSyncStatus(String id, RecordSyncStatus status) =>
      (update(trips)..where((t) => t.id.equals(id))).write(
        TripsCompanion(syncStatus: Value(status)),
      );

  @override
  Future<String?> displayName(String id) async => (await findById(id))?.title;
}
