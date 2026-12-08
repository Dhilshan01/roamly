// The base class of the five data repositories (trips, stops, expenses,
// journal, packing). It holds the ONE rule of offline-first writing:
//
//   1. write the change to the local database, and
//   2. add it to the outbox,
//   in the SAME transaction, then ask the sync engine to push soon.
//
// Because of (1) the UI updates instantly (it watches the local database),
// whether we are online or not. Because of (2) the change reaches the server
// later, when the sync engine runs.

import 'package:uuid/uuid.dart';

import '../local/app_database.dart';
import '../sync/outbox.dart';

abstract class LocalFirstRepository {
  LocalFirstRepository(this.db, {required this.onLocalChange});

  final AppDatabase db;

  /// Called after every local write. In the app it schedules a sync about two
  /// seconds later (see SyncService.scheduleSync); in tests it does nothing.
  final void Function() onLocalChange;

  static const _uuid = Uuid();

  /// Ids are created on the phone (UUID v4), so a record made offline keeps
  /// the same id once it reaches the server.
  String newId() => _uuid.v4();

  /// The current time in UTC, used for createdAt/updatedAt/deletedAt.
  DateTime now() => DateTime.now().toUtc();

  /// Runs [writeLocal] and queues the change, in one transaction.
  ///
  /// [onCancelledOut] runs (inside the transaction) when the change cancels a
  /// queued create (create + delete): the record never reached the server,
  /// so the local row can simply be removed.
  Future<void> saveAndQueue({
    required Future<void> Function() writeLocal,
    required EntityType entity,
    required String recordId,
    String? parentId,
    required OutboxOperation operation,
    Map<String, dynamic> payload = const {},
    int? baseVersion,
    Future<void> Function()? onCancelledOut,
  }) async {
    await db.transaction(() async {
      await writeLocal();
      final stillQueued = await db.outboxDao.enqueue(
        entity: entity,
        recordId: recordId,
        parentId: parentId,
        operation: operation,
        payload: payload,
        baseVersion: baseVersion,
      );
      if (!stillQueued && onCancelledOut != null) await onCancelledOut();
    });
    onLocalChange();
  }
}
