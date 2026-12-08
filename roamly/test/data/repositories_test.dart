// Local-first repositories: a write updates the local table AND the outbox.

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roamly/data/local/app_database.dart';
import 'package:roamly/data/repositories/stop_repository.dart';
import 'package:roamly/data/repositories/trip_repository.dart';
import 'package:roamly/data/sync/outbox.dart';
import 'package:roamly/domain/models/record_sync_status.dart';

void main() {
  late AppDatabase db;
  late TripRepository trips;
  late StopRepository stops;
  var localChanges = 0;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    localChanges = 0;
    trips = TripRepository(db, onLocalChange: () => localChanges++);
    stops = StopRepository(db, onLocalChange: () => localChanges++);
  });
  tearDown(() => db.close());

  Future<String> createTrip() async => (await trips.createTrip(
    title: 'Kandy',
    destination: 'Kandy, LK',
    startDate: DateTime(2026, 12, 24),
    endDate: DateTime(2026, 12, 28),
    budget: 60000,
    currency: 'LKR',
  )).id;

  test('creating offline saves a pending row and one outbox entry', () async {
    final id = await createTrip();

    final trip = await db.tripsDao.findById(id);
    expect(trip!.syncStatus, RecordSyncStatus.pending);
    final entries = await db.outboxDao.readyToSend();
    expect(entries.single.operation, OutboxOperation.create);
    expect(localChanges, 1);
  });

  test(
    'deleting an unsynced trip removes it and all queued children',
    () async {
      final id = await createTrip();
      await stops.createStop(tripId: id, dayNo: 1, title: 'Temple');

      await trips.deleteTrip(id);

      expect(await db.tripsDao.findById(id), isNull);
      expect(await db.outboxDao.countAll(), 0);
    },
  );

  test('editing a synced trip queues an update based on its version', () async {
    final id = await createTrip();
    // Pretend the create was pushed: the server answered with version 1.
    await db.outboxDao.removeAllForRecord(id);
    await db.tripsDao.setSyncStatus(id, RecordSyncStatus.synced);

    final trip = (await db.tripsDao.findById(id))!;
    await trips.updateTrip(trip.copyWith(title: 'Kandy & Ella'));

    final entry = (await db.outboxDao.readyToSend()).single;
    expect(entry.operation, OutboxOperation.update);
    expect(entry.baseVersion, 1);
    expect((await db.tripsDao.findById(id))!.title, 'Kandy & Ella');
  });
}
