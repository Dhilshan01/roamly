// Database queries for packing items.

import 'package:drift/drift.dart';

import '../../../domain/models/packing_item.dart';
import '../../../domain/models/record_sync_status.dart';
import '../app_database.dart';
import '../tables.dart';
import 'syncable_dao.dart';

part 'packing_dao.g.dart';

@DriftAccessor(tables: [PackingItems])
class PackingDao extends DatabaseAccessor<AppDatabase>
    with _$PackingDaoMixin
    implements SyncableDao {
  PackingDao(super.attachedDatabase);

  Stream<List<PackingItem>> watchForTrip(String tripId) =>
      (select(packingItems)
            ..where((p) => p.tripId.equals(tripId) & p.deletedAt.isNull())
            ..orderBy([
              (p) => OrderingTerm.asc(p.category),
              (p) => OrderingTerm.asc(p.name),
            ]))
          .watch();

  Stream<List<PackingItem>> watchAll() =>
      (select(packingItems)..where((p) => p.deletedAt.isNull())).watch();

  Future<PackingItem?> findById(String id) =>
      (select(packingItems)..where((p) => p.id.equals(id))).getSingleOrNull();

  Future<void> upsert(PackingItem item) =>
      into(packingItems).insertOnConflictUpdate(item.toInsertable());

  @override
  Future<void> saveFromServer(
    Map<String, dynamic> json, {
    RecordSyncStatus status = RecordSyncStatus.synced,
  }) => upsert(PackingItem.fromJson(json).copyWith(syncStatus: status));

  @override
  Future<void> deleteForever(String id) =>
      (delete(packingItems)..where((p) => p.id.equals(id))).go();

  @override
  Future<void> setVersion(String id, int version) =>
      (update(packingItems)..where((p) => p.id.equals(id))).write(
        PackingItemsCompanion(version: Value(version)),
      );

  @override
  Future<void> setSyncStatus(String id, RecordSyncStatus status) =>
      (update(packingItems)..where((p) => p.id.equals(id))).write(
        PackingItemsCompanion(syncStatus: Value(status)),
      );

  @override
  Future<String?> displayName(String id) async => (await findById(id))?.name;
}
