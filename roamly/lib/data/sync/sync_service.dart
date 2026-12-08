// SyncService: keeps the local database and the server in step.
//
// One sync = PUSH, then PULL:
//
//   PUSH  send the outbox, oldest first (so a trip is created before its stops)
//         create -> POST (with our id), update -> PUT, patch -> PATCH,
//         delete -> DELETE, each carrying the version the change was based on.
//           success       -> save the server's copy locally, remove the entry
//           409 conflict  -> the SERVER WINS: keep its copy, drop our change,
//                            and record a notice for the user
//           404           -> the record is gone on the server: drop it
//           400 etc.      -> mark the entry failed, keep it, carry on with
//                            the other records
//           offline / timeout / 5xx -> stop, retry later with backoff
//           401           -> stop (the auth layer logs the user out)
//
//   PULL  GET /sync/changes?since=<last server time> and save every changed
//         record locally, except records that still have a local change
//         waiting (local unsynced changes win until they are pushed).
//
// When does it run? On login/app start, when the network comes back, about
// 2 seconds after each local write (debounced), on pull-to-refresh and from
// "Sync now". Only one sync runs at a time (the _running flag).

import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/record_sync_status.dart';
import '../local/app_database.dart';
import '../local/daos/meta_dao.dart';
import '../local/daos/outbox_dao.dart';
import '../remote/resource_api.dart';
import '../remote/sync_api.dart';
import 'connectivity_service.dart';
import 'outbox.dart';

/// The live state of the sync engine (counts come from the database, see
/// sync_status.dart).
class SyncRunState {
  const SyncRunState({
    this.isOnline = true,
    this.isSyncing = false,
    this.lastSyncedAt,
    this.lastError,
  });

  final bool isOnline;
  final bool isSyncing;
  final DateTime? lastSyncedAt;

  /// A friendly message about the last sync failure, or null.
  final String? lastError;

  SyncRunState copyWith({
    bool? isOnline,
    bool? isSyncing,
    DateTime? lastSyncedAt,
    String? Function()? lastError,
  }) => SyncRunState(
    isOnline: isOnline ?? this.isOnline,
    isSyncing: isSyncing ?? this.isSyncing,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    lastError: lastError != null ? lastError() : this.lastError,
  );
}

class SyncService {
  SyncService({
    required this.db,
    required this.apiFor,
    required this.syncApi,
    required this.connectivity,
    this.debounce = const Duration(seconds: 2),
  });

  final AppDatabase db;

  /// Returns the ResourceApi for an entity (a function, so tests can pass mocks).
  final ResourceApi Function(EntityType entity) apiFor;
  final SyncApi syncApi;
  final ConnectivityService connectivity;

  /// How long to wait after a local write before syncing, so that several
  /// quick edits are sent together.
  final Duration debounce;

  OutboxDao get _outbox => db.outboxDao;
  MetaDao get _meta => db.metaDao;

  // ---- State, exposed as a stream for the SyncStatus provider ----

  SyncRunState _state = const SyncRunState();
  SyncRunState get state => _state;
  final _states = StreamController<SyncRunState>.broadcast();

  /// The current state first, then every change.
  Stream<SyncRunState> get states async* {
    yield _state;
    yield* _states.stream;
  }

  void _emit(SyncRunState next) {
    _state = next;
    if (!_states.isClosed) _states.add(next);
  }

  // ---- Lifecycle ----

  bool _started = false; // true while a user is logged in
  bool _running = false; // the lock: true while a sync is running
  bool _runAgain = false; // a sync was requested while one was running
  bool _needsFullPull = false; // next pull ignores `since` (re-download all)
  // Records whose change hit a conflict in the CURRENT run. The pull that
  // follows downloads them again (they just changed on the server) and must
  // keep their "conflict" warning instead of marking them synced.
  final _conflictedThisRun = <String>{};
  Timer? _debounceTimer;
  Timer? _retryTimer;
  int _failedRuns = 0; // consecutive network failures, for the backoff
  StreamSubscription<bool>? _networkSub;

  /// Called after login / on app start with a saved session.
  Future<void> start() async {
    if (_started) return;
    _started = true;

    // A sync that was interrupted (app killed) may have left an entry
    // marked as being sent.
    await _outbox.resetInFlight();
    final last = await _meta.getValue(MetaKeys.lastSyncedAt);
    _emit(
      _state.copyWith(
        lastSyncedAt: last == null ? null : DateTime.tryParse(last),
      ),
    );

    _networkSub = connectivity.onNetworkChanged.listen((hasNetwork) {
      if (hasNetwork) {
        // Only a hint: the sync itself finds out if the server is reachable.
        _retryTimer?.cancel();
        syncNow();
      } else {
        _emit(_state.copyWith(isOnline: false));
      }
    });

    await syncNow();
  }

  /// Called on logout: stop all timers and listeners.
  void stop() {
    _started = false;
    _debounceTimer?.cancel();
    _retryTimer?.cancel();
    _networkSub?.cancel();
    _networkSub = null;
    _failedRuns = 0;
    _emit(const SyncRunState());
  }

  void dispose() {
    stop();
    _states.close();
  }

  /// Asks for a sync soon. Many calls within [debounce] lead to ONE sync.
  void scheduleSync() {
    if (!_started) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, syncNow);
  }

  /// Runs a sync now (or right after the one that is running).
  Future<void> syncNow() async {
    if (!_started) return;
    if (_running) {
      _runAgain = true;
      return;
    }
    _running = true;
    _conflictedThisRun.clear();
    _debounceTimer?.cancel();
    _emit(_state.copyWith(isSyncing: true));

    try {
      await _push();
      await _pull();

      final now = DateTime.now();
      await _meta.setValue(MetaKeys.lastSyncedAt, now.toIso8601String());
      _failedRuns = 0;
      _emit(
        _state.copyWith(
          isOnline: true,
          lastSyncedAt: now,
          lastError: () => null,
        ),
      );
    } on AppException catch (e) {
      _handleRunFailure(e);
    } catch (e) {
      _emit(
        _state.copyWith(
          lastError: () => 'Sync failed unexpectedly. Please try again.',
        ),
      );
    } finally {
      _running = false;
      _emit(_state.copyWith(isSyncing: false));
      if (_runAgain && _started) {
        _runAgain = false;
        unawaited(syncNow());
      }
    }
  }

  /// The whole run stopped (offline, server down, session expired).
  void _handleRunFailure(AppException e) {
    if (e.type == AppErrorType.unauthorized) {
      // The AuthInterceptor has already told AuthNotifier to log out.
      _emit(_state.copyWith(lastError: () => e.message));
      return;
    }
    if (e.isRetryable) {
      // Try again later, waiting longer each time: 5s, 10s, 20s ... max 5 min.
      _failedRuns++;
      final seconds = min(5 * pow(2, _failedRuns - 1).toInt(), 300);
      _retryTimer?.cancel();
      _retryTimer = Timer(Duration(seconds: seconds), syncNow);
      _emit(
        _state.copyWith(
          // A server error (5xx) means we ARE online, the server is just failing.
          isOnline: e.type == AppErrorType.server,
          lastError: () => e.message,
        ),
      );
      return;
    }
    _emit(_state.copyWith(lastError: () => e.message));
  }

  // =========================================================================
  // PUSH
  // =========================================================================

  Future<void> _push() async {
    // Records whose change failed in this run. Later changes to the same
    // record, or to its children, are skipped; unrelated records carry on.
    final blocked = <String>{};

    for (final queued in await _outbox.readyToSend()) {
      if (!_started) return; // logged out in the middle of a sync
      if (blocked.contains(queued.recordId) ||
          blocked.contains(queued.parentId)) {
        continue;
      }

      // Mark it as being sent, then read it again: it may have been merged
      // with a newer edit (or cancelled) since the list was read.
      await _outbox.setInFlight(queued.id, true);
      final entry = await _outbox.findById(queued.id);
      if (entry == null) continue;

      try {
        final serverRow = await _send(entry);
        await _onPushed(entry, serverRow);
      } on AppException catch (e) {
        final stopRun = await _onPushFailed(entry, e);
        if (stopRun) rethrow;
        if (e.code != 'VERSION_CONFLICT' && e.type != AppErrorType.notFound) {
          blocked.add(entry.recordId);
        }
      } catch (e) {
        // A bug or unexpected response: don't loop on it forever.
        await _outbox.markFailed(entry.id, 'Unexpected error: $e');
        blocked.add(entry.recordId);
      }
    }
  }

  /// Sends one outbox entry and returns the server's copy of the record.
  Future<Map<String, dynamic>> _send(OutboxEntry entry) {
    final api = apiFor(entry.entity);
    final fields = OutboxDao.decodePayload(entry);
    final version = entry.baseVersion ?? 1;

    return switch (entry.operation) {
      OutboxOperation.create => api.create(
        id: entry.recordId,
        tripId: entry.parentId,
        fields: fields,
      ),
      OutboxOperation.update => api.update(
        entry.recordId,
        fields,
        version: version,
      ),
      OutboxOperation.patch => api.patch(
        entry.recordId,
        fields,
        version: version,
      ),
      OutboxOperation.delete => api.delete(
        entry.recordId,
        version: entry.baseVersion,
      ),
    };
  }

  /// The server accepted the change.
  Future<void> _onPushed(
    OutboxEntry entry,
    Map<String, dynamic> serverRow,
  ) async {
    final dao = db.daoFor(entry.entity);
    await db.transaction(() async {
      await _outbox.remove(entry.id);

      // Deleted on the server: remove it from the phone for good.
      if (entry.operation == OutboxOperation.delete ||
          serverRow['deleted_at'] != null) {
        await dao.deleteForever(entry.recordId);
        return;
      }

      final newVersion = serverRow['version'] as int;
      if (await _outbox.hasQueued(entry.recordId)) {
        // The user edited the record again WHILE this was being sent. Keep
        // their newer local values; just move everything to the new version.
        await _outbox.rebase(entry.recordId, newVersion);
        await dao.setVersion(entry.recordId, newVersion);
      } else {
        await dao.saveFromServer(serverRow);
      }
    });
  }

  /// Handles a rejected change. Returns true when the whole sync must stop.
  Future<bool> _onPushFailed(OutboxEntry entry, AppException e) async {
    // 409 VERSION_CONFLICT: someone changed (or deleted) it on another device.
    final current = e.conflictCurrent;
    if (e.code == 'VERSION_CONFLICT' && current != null) {
      await _resolveConflict(entry, current);
      return false;
    }

    // 404: the record (or, for a create, its trip) no longer exists.
    if (e.type == AppErrorType.notFound) {
      final dao = db.daoFor(entry.entity);
      final name = await dao.displayName(entry.recordId);
      await db.transaction(() async {
        await _outbox.removeAllForRecord(entry.recordId);
        await dao.deleteForever(entry.recordId);
        if (entry.operation != OutboxOperation.delete) {
          await _meta.addNotice(
            entity: entry.entity,
            recordId: entry.recordId,
            title: name ?? entry.entity.label,
            message:
                'This ${entry.entity.label} (or its trip) was deleted on '
                'another device, so your change could not be saved.',
          );
        }
      });
      return false;
    }

    // Offline, timeout, server error, expired session: stop and retry later.
    if (e.isRetryable || e.type == AppErrorType.unauthorized) {
      await _outbox.recordRetry(entry, e.message);
      return true;
    }

    // Anything else (400 validation, other 409s): the server will never
    // accept this change as it is. Keep it, show it, move on.
    await _outbox.markFailed(entry.id, e.message);
    return false;
  }

  /// The server wins: replace the local record with the server's copy, drop
  /// our queued change(s) and tell the user.
  Future<void> _resolveConflict(
    OutboxEntry entry,
    Map<String, dynamic> current,
  ) async {
    final dao = db.daoFor(entry.entity);
    final deletedOnServer = current['deleted_at'] != null;
    final label = entry.entity.label;
    final name =
        current['title'] ??
        current['name'] ??
        await dao.displayName(entry.recordId);

    _conflictedThisRun.add(entry.recordId);
    await db.transaction(() async {
      await _outbox.removeAllForRecord(entry.recordId);
      if (deletedOnServer) {
        await dao.deleteForever(entry.recordId);
      } else {
        await dao.saveFromServer(current, status: RecordSyncStatus.conflict);
      }
      await _meta.addNotice(
        entity: entry.entity,
        recordId: entry.recordId,
        title: name?.toString() ?? label,
        message: deletedOnServer
            ? 'This $label was deleted on another device.'
            : 'This $label was changed on another device; '
                  'the latest version was kept.',
      );
    });

    // Our trip delete was rejected, so the trip is back, but its children
    // were deleted locally. Re-download everything to restore them.
    if (entry.entity == EntityType.trip &&
        entry.operation == OutboxOperation.delete &&
        !deletedOnServer) {
      _needsFullPull = true;
    }
  }

  // =========================================================================
  // PULL
  // =========================================================================

  Future<void> _pull() async {
    final since = _needsFullPull
        ? null
        : await _meta.getValue(MetaKeys.lastServerTime);
    final changes = await syncApi.changes(since: since);

    // Records with a local change still waiting: local wins until pushed.
    final waiting = await _outbox.queuedRecordIds();
    final deletingTrips = await _outbox.tripsBeingDeleted();

    await db.transaction(() async {
      // EntityType.values starts with trips, so parents are saved first.
      for (final entity in EntityType.values) {
        final dao = db.daoFor(entity);
        for (final row in changes.records[entity]!) {
          final id = row['id'] as String;
          if (waiting.contains(id) || deletingTrips.contains(row['trip_id'])) {
            continue;
          }
          if (row['deleted_at'] != null) {
            await dao.deleteForever(id);
          } else {
            await dao.saveFromServer(
              row,
              status: _conflictedThisRun.contains(id)
                  ? RecordSyncStatus.conflict
                  : RecordSyncStatus.synced,
            );
          }
        }
      }
      await _meta.setValue(MetaKeys.lastServerTime, changes.serverTime);
    });
    _needsFullPull = false;
  }

  // =========================================================================
  // Actions from the sync details sheet / Profile screen
  // =========================================================================

  /// Tries all failed changes again.
  Future<void> retryFailed() async {
    await _outbox.clearFailed();
    await syncNow();
  }

  /// Throws away a failed change and brings back the server's version.
  Future<void> discardFailed(int entryId) async {
    final entry = await _outbox.findById(entryId);
    if (entry == null) return;
    await db.transaction(() async {
      await _outbox.remove(entry.id);
      if (entry.operation == OutboxOperation.create) {
        // It never reached the server, so it (and its children) just go.
        if (entry.entity == EntityType.trip) {
          await _outbox.removeChildrenOf(entry.recordId);
        }
        await db.daoFor(entry.entity).deleteForever(entry.recordId);
      }
    });
    // Re-download everything so an edited/deleted record gets the server copy.
    _needsFullPull = true;
    await syncNow();
  }

  /// The user has read the conflict notices.
  Future<void> dismissConflicts() => db.dismissConflicts();
}

/// The app's single SyncService.
final syncServiceProvider = Provider<SyncService>((ref) {
  final service = SyncService(
    db: ref.watch(appDatabaseProvider),
    apiFor: (entity) => ref.read(resourceApiProvider(entity)),
    syncApi: ref.watch(syncApiProvider),
    connectivity: ref.watch(connectivityServiceProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});
