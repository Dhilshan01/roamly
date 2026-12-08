// StopRepository: itinerary stops of a trip. Same pattern as TripRepository.

import '../../core/errors/app_exception.dart';
import '../../domain/models/record_sync_status.dart';
import '../../domain/models/stop.dart';
import '../sync/outbox.dart';
import 'local_first_repository.dart';

class StopRepository extends LocalFirstRepository {
  StopRepository(super.db, {required super.onLocalChange});

  Stream<List<Stop>> watchStops(String tripId) =>
      db.stopsDao.watchForTrip(tripId);

  Stream<List<Stop>> watchAllStops() => db.stopsDao.watchAll();

  Future<Stop> createStop({
    required String tripId,
    required int dayNo,
    required String title,
    String? location,
    String? startTime,
    String? notes,
  }) async {
    final time = now();
    final stop = Stop(
      id: newId(),
      tripId: tripId,
      dayNo: dayNo,
      title: title.trim(),
      location: location,
      startTime: startTime,
      notes: notes,
      orderIndex: 0,
      version: 1,
      createdAt: time,
      updatedAt: time,
      syncStatus: RecordSyncStatus.pending,
    );
    await saveAndQueue(
      writeLocal: () => db.stopsDao.upsert(stop),
      entity: EntityType.stop,
      recordId: stop.id,
      parentId: tripId,
      operation: OutboxOperation.create,
      payload: stop.toJson(),
    );
    return stop;
  }

  Future<void> updateStop(Stop edited) async {
    final current = await db.stopsDao.findById(edited.id);
    if (current == null || current.deletedAt != null) {
      throw const AppException(
        AppErrorType.notFound,
        'This stop no longer exists.',
      );
    }
    final stop = edited.copyWith(
      version: current.version,
      updatedAt: now(),
      syncStatus: RecordSyncStatus.pending,
    );
    await saveAndQueue(
      writeLocal: () => db.stopsDao.upsert(stop),
      entity: EntityType.stop,
      recordId: stop.id,
      parentId: stop.tripId,
      operation: OutboxOperation.update,
      payload: stop.toJson(),
      baseVersion: current.version,
    );
  }

  Future<void> deleteStop(String id) async {
    final current = await db.stopsDao.findById(id);
    if (current == null) return;
    await saveAndQueue(
      writeLocal: () => db.stopsDao.upsert(
        current.copyWith(
          deletedAt: () => now(),
          syncStatus: RecordSyncStatus.pending,
        ),
      ),
      entity: EntityType.stop,
      recordId: id,
      parentId: current.tripId,
      operation: OutboxOperation.delete,
      baseVersion: current.version,
      onCancelledOut: () => db.stopsDao.deleteForever(id),
    );
  }
}
