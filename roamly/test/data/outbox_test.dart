// Tests for the outbox coalescing rules: the pure function, and the DAO that
// applies it inside the in-memory database.

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roamly/data/local/app_database.dart';
import 'package:roamly/data/local/daos/outbox_dao.dart';
import 'package:roamly/data/sync/outbox.dart';

void main() {
  group('coalesceChanges (pure rules)', () {
    test('create + update merges the fields into the create', () {
      final result = coalesceChanges(
        const QueuedChange(
          operation: OutboxOperation.create,
          payload: {'title': 'Kandy', 'budget': 100},
        ),
        const QueuedChange(
          operation: OutboxOperation.update,
          payload: {'title': 'Kandy trip'},
          baseVersion: 1,
        ),
      );
      expect(result!.operation, OutboxOperation.create);
      expect(result.payload, {'title': 'Kandy trip', 'budget': 100});
      expect(result.baseVersion, isNull);
    });

    test('update + update keeps the ORIGINAL baseVersion', () {
      final result = coalesceChanges(
        const QueuedChange(
          operation: OutboxOperation.update,
          payload: {'title': 'A'},
          baseVersion: 3,
        ),
        const QueuedChange(
          operation: OutboxOperation.update,
          payload: {'title': 'B'},
          baseVersion: 3,
        ),
      );
      expect(result!.operation, OutboxOperation.update);
      expect(result.payload['title'], 'B');
      expect(result.baseVersion, 3);
    });

    test('create + delete cancel out', () {
      final result = coalesceChanges(
        const QueuedChange(operation: OutboxOperation.create, payload: {}),
        const QueuedChange(operation: OutboxOperation.delete, payload: {}),
      );
      expect(result, isNull);
    });

    test('update + delete becomes a delete with the original version', () {
      final result = coalesceChanges(
        const QueuedChange(
          operation: OutboxOperation.update,
          payload: {'title': 'A'},
          baseVersion: 5,
        ),
        const QueuedChange(
          operation: OutboxOperation.delete,
          payload: {},
          baseVersion: 6,
        ),
      );
      expect(result!.operation, OutboxOperation.delete);
      expect(result.baseVersion, 5);
    });

    test('patch + update becomes an update', () {
      final result = coalesceChanges(
        const QueuedChange(
          operation: OutboxOperation.patch,
          payload: {'is_packed': true},
          baseVersion: 2,
        ),
        const QueuedChange(
          operation: OutboxOperation.update,
          payload: {'name': 'Passport'},
          baseVersion: 2,
        ),
      );
      expect(result!.operation, OutboxOperation.update);
      expect(result.payload, {'is_packed': true, 'name': 'Passport'});
    });
  });

  group('OutboxDao.enqueue (in-memory database)', () {
    late AppDatabase db;

    setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<bool> queue(OutboxOperation op, Map<String, dynamic> payload) =>
        db.outboxDao.enqueue(
          entity: EntityType.trip,
          recordId: 'trip-1',
          operation: op,
          payload: payload,
          baseVersion: op == OutboxOperation.create ? null : 1,
        );

    test('a create followed by two updates is ONE create entry', () async {
      await queue(OutboxOperation.create, {'title': 'A'});
      await queue(OutboxOperation.update, {'title': 'B'});
      await queue(OutboxOperation.update, {'budget': 50});

      final entries = await db.outboxDao.readyToSend();
      expect(entries, hasLength(1));
      expect(entries.single.operation, OutboxOperation.create);
      expect(OutboxDao.decodePayload(entries.single), {
        'title': 'B',
        'budget': 50,
      });
    });

    test('create then delete leaves the outbox empty', () async {
      await queue(OutboxOperation.create, {'title': 'A'});
      final kept = await queue(OutboxOperation.delete, {});
      expect(kept, isFalse);
      expect(await db.outboxDao.countAll(), 0);
    });

    test('an edit is NOT merged into an entry that is being sent', () async {
      await queue(OutboxOperation.update, {'title': 'A'});
      final first = (await db.outboxDao.readyToSend()).single;
      await db.outboxDao.setInFlight(first.id, true);

      await queue(OutboxOperation.update, {'title': 'B'});

      final entries = await db.outboxDao.readyToSend();
      expect(entries, hasLength(2));
      expect(OutboxDao.decodePayload(entries.first), {'title': 'A'});
      expect(OutboxDao.decodePayload(entries.last), {'title': 'B'});
    });
  });
}
