// SyncService: what happens to the local database when a push succeeds,
// hits a version conflict, or fails because the phone is offline.
// The API is mocked with mocktail; the database is a real in-memory SQLite.

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:roamly/core/errors/app_exception.dart';
import 'package:roamly/data/local/app_database.dart';
import 'package:roamly/data/remote/resource_api.dart';
import 'package:roamly/data/remote/sync_api.dart';
import 'package:roamly/data/repositories/trip_repository.dart';
import 'package:roamly/data/sync/connectivity_service.dart';
import 'package:roamly/data/sync/outbox.dart';
import 'package:roamly/data/sync/sync_service.dart';
import 'package:roamly/domain/models/record_sync_status.dart';

class MockResourceApi extends Mock implements ResourceApi {}

class MockSyncApi extends Mock implements SyncApi {}

/// No real network in tests: connectivity never changes.
class FakeConnectivity implements ConnectivityService {
  @override
  Stream<bool> get onNetworkChanged => const Stream.empty();
  @override
  Future<bool> hasNetwork() async => true;
}

/// A trip row as the server would return it.
Map<String, dynamic> serverTrip(
  String id, {
  String title = 'Kandy',
  int version = 1,
}) => {
  'id': id,
  'user_id': 'u1',
  'title': title,
  'destination': 'Kandy, LK',
  'start_date': '2026-12-24',
  'end_date': '2026-12-28',
  'budget': 60000,
  'currency': 'LKR',
  'cover_image': null,
  'created_at': '2026-12-01T10:00:00.000Z',
  'updated_at': '2026-12-01T10:00:00.000Z',
  'deleted_at': null,
  'version': version,
};

void main() {
  late AppDatabase db;
  late MockResourceApi api;
  late MockSyncApi syncApi;
  late SyncService sync;
  late TripRepository trips;

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    registerFallbackValue(<String, dynamic>{});
  });

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    api = MockResourceApi();
    syncApi = MockSyncApi();
    sync = SyncService(
      db: db,
      apiFor: (_) => api,
      syncApi: syncApi,
      connectivity: FakeConnectivity(),
    );
    trips = TripRepository(db, onLocalChange: () {});

    // The pull returns nothing new unless a test says otherwise.
    when(() => syncApi.changes(since: any(named: 'since'))).thenAnswer(
      (_) async => const SyncChanges(
        serverTime: '2026-12-08T10:00:00.000Z',
        records: {
          EntityType.trip: [],
          EntityType.stop: [],
          EntityType.expense: [],
          EntityType.journal: [],
          EntityType.packing: [],
        },
      ),
    );
  });

  tearDown(() async {
    sync.dispose();
    await db.close();
  });

  Future<String> createTripOffline() async => (await trips.createTrip(
    title: 'Kandy',
    destination: 'Kandy, LK',
    startDate: DateTime(2026, 12, 24),
    endDate: DateTime(2026, 12, 28),
    budget: 60000,
    currency: 'LKR',
  )).id;

  test(
    'success: the create is POSTed with our id and the row is synced',
    () async {
      final id = await createTripOffline();
      when(
        () => api.create(
          id: any(named: 'id'),
          tripId: any(named: 'tripId'),
          fields: any(named: 'fields'),
        ),
      ).thenAnswer((_) async => serverTrip(id));

      await sync.start();

      verify(
        () => api.create(
          id: id,
          tripId: null,
          fields: any(named: 'fields'),
        ),
      ).called(1);
      expect(await db.outboxDao.countAll(), 0);
      expect(
        (await db.tripsDao.findById(id))!.syncStatus,
        RecordSyncStatus.synced,
      );
      expect(sync.state.isOnline, isTrue);
      expect(sync.state.lastSyncedAt, isNotNull);
    },
  );

  test(
    '409 VERSION_CONFLICT: the server copy wins and a notice is saved',
    () async {
      // A trip that is already on the server (version 1)...
      await db.tripsDao.saveFromServer(serverTrip('t1'));
      final trip = (await db.tripsDao.findById('t1'))!;
      // ...edited on this phone...
      await trips.updateTrip(trip.copyWith(title: 'My edit'));
      // ...but meanwhile someone else changed it to version 3.
      when(
        () => api.update(any(), any(), version: any(named: 'version')),
      ).thenThrow(
        AppException(
          AppErrorType.conflict,
          'This record was changed on another device',
          code: 'VERSION_CONFLICT',
          statusCode: 409,
          details: {
            'current': serverTrip('t1', title: 'Other device edit', version: 3),
          },
        ),
      );

      await sync.start();

      final local = (await db.tripsDao.findById('t1'))!;
      expect(local.title, 'Other device edit');
      expect(local.version, 3);
      expect(local.syncStatus, RecordSyncStatus.conflict);
      expect(await db.outboxDao.countAll(), 0);
      final notices = await db.metaDao.watchNotices().first;
      expect(notices.single.message, contains('changed on another device'));
    },
  );

  test(
    'network error: the change stays queued and the app shows offline',
    () async {
      final id = await createTripOffline();
      when(
        () => api.create(
          id: any(named: 'id'),
          tripId: any(named: 'tripId'),
          fields: any(named: 'fields'),
        ),
      ).thenThrow(
        const AppException(
          AppErrorType.network,
          "Can't reach the server. Check your internet connection.",
        ),
      );

      await sync.start();

      final entry = (await db.outboxDao.readyToSend()).single;
      expect(entry.recordId, id);
      expect(entry.attempts, 1);
      expect(entry.inFlight, isFalse);
      expect(sync.state.isOnline, isFalse);
      expect(sync.state.lastError, contains("Can't reach the server"));
      // The pull is not attempted when the push could not reach the server.
      verifyNever(() => syncApi.changes(since: any(named: 'since')));
    },
  );
}
