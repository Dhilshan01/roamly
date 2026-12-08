// PackingRepository: the packing checklist of a trip. Same pattern as
// TripRepository, plus togglePacked(), which is sent as a PATCH (only the
// is_packed field) instead of a full PUT.

import '../../core/errors/app_exception.dart';
import '../../domain/models/packing_item.dart';
import '../../domain/models/record_sync_status.dart';
import '../sync/outbox.dart';
import 'local_first_repository.dart';

class PackingRepository extends LocalFirstRepository {
  PackingRepository(super.db, {required super.onLocalChange});

  Stream<List<PackingItem>> watchItems(String tripId) =>
      db.packingDao.watchForTrip(tripId);

  Stream<List<PackingItem>> watchAllItems() => db.packingDao.watchAll();

  Future<PackingItem> createItem({
    required String tripId,
    required String name,
    required PackingCategory category,
  }) async {
    final time = now();
    final item = PackingItem(
      id: newId(),
      tripId: tripId,
      name: name.trim(),
      category: category,
      isPacked: false,
      version: 1,
      createdAt: time,
      updatedAt: time,
      syncStatus: RecordSyncStatus.pending,
    );
    await saveAndQueue(
      writeLocal: () => db.packingDao.upsert(item),
      entity: EntityType.packing,
      recordId: item.id,
      parentId: tripId,
      operation: OutboxOperation.create,
      payload: item.toJson(),
    );
    return item;
  }

  Future<PackingItem> _current(String id) async {
    final current = await db.packingDao.findById(id);
    if (current == null || current.deletedAt != null) {
      throw const AppException(
        AppErrorType.notFound,
        'This item no longer exists.',
      );
    }
    return current;
  }

  /// Renames / re-categorises an item (PUT).
  Future<void> updateItem(PackingItem edited) async {
    final current = await _current(edited.id);
    final item = edited.copyWith(
      version: current.version,
      updatedAt: now(),
      syncStatus: RecordSyncStatus.pending,
    );
    await saveAndQueue(
      writeLocal: () => db.packingDao.upsert(item),
      entity: EntityType.packing,
      recordId: item.id,
      parentId: item.tripId,
      operation: OutboxOperation.update,
      payload: item.toJson(),
      baseVersion: current.version,
    );
  }

  /// Ticks / unticks an item (PATCH with only is_packed).
  Future<void> togglePacked(String id) async {
    final current = await _current(id);
    final item = current.copyWith(
      isPacked: !current.isPacked,
      updatedAt: now(),
      syncStatus: RecordSyncStatus.pending,
    );
    await saveAndQueue(
      writeLocal: () => db.packingDao.upsert(item),
      entity: EntityType.packing,
      recordId: id,
      parentId: item.tripId,
      operation: OutboxOperation.patch,
      payload: {'is_packed': item.isPacked},
      baseVersion: current.version,
    );
  }

  Future<void> deleteItem(String id) async {
    final current = await db.packingDao.findById(id);
    if (current == null) return;
    await saveAndQueue(
      writeLocal: () => db.packingDao.upsert(
        current.copyWith(
          deletedAt: () => now(),
          syncStatus: RecordSyncStatus.pending,
        ),
      ),
      entity: EntityType.packing,
      recordId: id,
      parentId: current.tripId,
      operation: OutboxOperation.delete,
      baseVersion: current.version,
      onCancelledOut: () => db.packingDao.deleteForever(id),
    );
  }
}
