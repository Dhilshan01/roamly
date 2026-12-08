// TripRepository: the only way the app reads or changes trips.
// Reads come from the local database (watch streams); writes go to the local
// database AND the outbox (see LocalFirstRepository).

import '../../core/errors/app_exception.dart';
import '../../domain/models/record_sync_status.dart';
import '../../domain/models/trip.dart';
import '../sync/outbox.dart';
import 'local_first_repository.dart';

class TripRepository extends LocalFirstRepository {
  TripRepository(super.db, {required super.onLocalChange});

  Stream<List<Trip>> watchTrips() => db.tripsDao.watchAll();

  Stream<Trip?> watchTrip(String id) => db.tripsDao.watchById(id);

  Future<Trip> createTrip({
    required String title,
    required String destination,
    required DateTime startDate,
    required DateTime endDate,
    required double budget,
    required String currency,
  }) async {
    final time = now();
    final trip = Trip(
      id: newId(),
      title: title.trim(),
      destination: destination.trim(),
      startDate: startDate,
      endDate: endDate,
      budget: budget,
      currency: currency,
      version: 1,
      createdAt: time,
      updatedAt: time,
      syncStatus: RecordSyncStatus.pending,
    );
    await saveAndQueue(
      writeLocal: () => db.tripsDao.upsert(trip),
      entity: EntityType.trip,
      recordId: trip.id,
      operation: OutboxOperation.create,
      payload: trip.toJson(),
    );
    return trip;
  }

  /// Saves an edited trip. The version is taken from the database (not from
  /// [edited]) because a sync may have updated it while the form was open.
  Future<void> updateTrip(Trip edited) async {
    final current = await db.tripsDao.findById(edited.id);
    if (current == null || current.deletedAt != null) {
      throw const AppException(
        AppErrorType.notFound,
        'This trip no longer exists.',
      );
    }
    final trip = edited.copyWith(
      version: current.version,
      updatedAt: now(),
      syncStatus: RecordSyncStatus.pending,
    );
    await saveAndQueue(
      writeLocal: () => db.tripsDao.upsert(trip),
      entity: EntityType.trip,
      recordId: trip.id,
      operation: OutboxOperation.update,
      payload: trip.toJson(),
      baseVersion: current.version,
    );
  }

  /// Soft-deletes the trip and its children locally. Only the trip's delete is
  /// queued: the server deletes the children with it, so their own queued
  /// changes are dropped.
  Future<void> deleteTrip(String id) async {
    final current = await db.tripsDao.findById(id);
    if (current == null) return;
    await saveAndQueue(
      writeLocal: () async {
        await db.tripsDao.softDeleteWithChildren(id, now());
        await db.outboxDao.removeChildrenOf(id);
      },
      entity: EntityType.trip,
      recordId: id,
      operation: OutboxOperation.delete,
      baseVersion: current.version,
      onCancelledOut: () => db.tripsDao.deleteForever(id),
    );
  }
}
