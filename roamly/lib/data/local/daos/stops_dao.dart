// Database queries for itinerary stops.

import 'package:drift/drift.dart';

import '../../../domain/models/record_sync_status.dart';
import '../../../domain/models/stop.dart';
import '../app_database.dart';
import '../tables.dart';
import 'syncable_dao.dart';

part 'stops_dao.g.dart';

@DriftAccessor(tables: [Stops])
class StopsDao extends DatabaseAccessor<AppDatabase>
    with _$StopsDaoMixin
    implements SyncableDao {
  StopsDao(super.attachedDatabase);

  /// Ordered like the itinerary: by day, then time (stops without a time last).
  List<OrderingTerm Function($StopsTable)> get _itineraryOrder => [
    (s) => OrderingTerm.asc(s.dayNo),
    (s) => OrderingTerm(expression: s.startTime, nulls: NullsOrder.last),
    (s) => OrderingTerm.asc(s.orderIndex),
    (s) => OrderingTerm.asc(s.createdAt),
  ];

  Stream<List<Stop>> watchForTrip(String tripId) =>
      (select(stops)
            ..where((s) => s.tripId.equals(tripId) & s.deletedAt.isNull())
            ..orderBy(_itineraryOrder))
          .watch();

  /// Every stop of every trip (for the dashboard).
  Stream<List<Stop>> watchAll() =>
      (select(stops)
            ..where((s) => s.deletedAt.isNull())
            ..orderBy(_itineraryOrder))
          .watch();

  Future<Stop?> findById(String id) =>
      (select(stops)..where((s) => s.id.equals(id))).getSingleOrNull();

  Future<void> upsert(Stop stop) =>
      into(stops).insertOnConflictUpdate(stop.toInsertable());

  @override
  Future<void> saveFromServer(
    Map<String, dynamic> json, {
    RecordSyncStatus status = RecordSyncStatus.synced,
  }) => upsert(Stop.fromJson(json).copyWith(syncStatus: status));

  @override
  Future<void> deleteForever(String id) =>
      (delete(stops)..where((s) => s.id.equals(id))).go();

  @override
  Future<void> setVersion(String id, int version) =>
      (update(stops)..where((s) => s.id.equals(id))).write(
        StopsCompanion(version: Value(version)),
      );

  @override
  Future<void> setSyncStatus(String id, RecordSyncStatus status) =>
      (update(stops)..where((s) => s.id.equals(id))).write(
        StopsCompanion(syncStatus: Value(status)),
      );

  @override
  Future<String?> displayName(String id) async => (await findById(id))?.title;
}
