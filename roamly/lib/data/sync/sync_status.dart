// The app-wide SYNC STATUS: everything the UI shows about syncing
// (the badge in the app bar, the details sheet, the Profile sync section).
//
// It combines two sources:
//   - the sync engine's live state (online? syncing? last error?)
//   - counts read from the database (pending/failed changes, conflict notices),
//     which are watch() streams, so they update by themselves.
//
// SyncStatusNotifier is the view model: widgets read its state and call its
// methods (syncNow, retryFailed, ...), never the SyncService directly.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../local/app_database.dart';
import '../local/daos/outbox_dao.dart';
import 'outbox.dart';
import 'sync_service.dart';

/// A change the server rejected (e.g. a validation error), shown to the user.
class FailedChange {
  const FailedChange({
    required this.id,
    required this.entity,
    required this.operation,
    required this.title,
    required this.error,
  });

  final int id; // outbox entry id
  final EntityType entity;
  final OutboxOperation operation;
  final String title;
  final String error;
}

/// "This trip was changed on another device; the latest version was kept."
class SyncNotice {
  const SyncNotice({
    required this.title,
    required this.message,
    required this.time,
  });

  final String title;
  final String message;
  final DateTime time;
}

/// What the SyncStatusBadge shows, in order of importance.
enum SyncBadgeState { offline, syncing, error, pending, synced }

class SyncStatus {
  const SyncStatus({
    required this.isOnline,
    required this.isSyncing,
    required this.pendingCount,
    required this.failedChanges,
    required this.lastSyncedAt,
    required this.lastError,
    required this.notices,
  });

  final bool isOnline;
  final bool isSyncing;
  final int pendingCount; // changes waiting to be sent
  final List<FailedChange> failedChanges; // changes the server rejected
  final DateTime? lastSyncedAt;
  final String? lastError;
  final List<SyncNotice> notices; // recent conflicts

  int get failedCount => failedChanges.length;

  SyncBadgeState get badge {
    if (isSyncing) return SyncBadgeState.syncing;
    if (!isOnline) return SyncBadgeState.offline;
    if (failedCount > 0 || lastError != null) return SyncBadgeState.error;
    if (pendingCount > 0) return SyncBadgeState.pending;
    return SyncBadgeState.synced;
  }
}

// ---- The streams SyncStatus is built from ----

final _runStateProvider = StreamProvider<SyncRunState>(
  (ref) => ref.watch(syncServiceProvider).states,
);

final _pendingCountProvider = StreamProvider<int>(
  (ref) => ref.watch(appDatabaseProvider).outboxDao.watchPendingCount(),
);

final _failedChangesProvider = StreamProvider<List<FailedChange>>((ref) {
  return ref
      .watch(appDatabaseProvider)
      .outboxDao
      .watchFailed()
      .map(
        (entries) => [
          for (final e in entries)
            FailedChange(
              id: e.id,
              entity: e.entity,
              operation: e.operation,
              title: _titleFromPayload(e),
              error: e.lastError ?? 'Rejected by the server',
            ),
        ],
      );
});

String _titleFromPayload(OutboxEntry entry) {
  final payload = OutboxDao.decodePayload(entry);
  final title = payload['title'] ?? payload['name'] ?? payload['text'];
  return title?.toString() ?? 'A ${entry.entity.label}';
}

final _noticesProvider = StreamProvider<List<SyncNotice>>((ref) {
  return ref
      .watch(appDatabaseProvider)
      .metaDao
      .watchNotices()
      .map(
        (rows) => [
          for (final n in rows)
            SyncNotice(title: n.title, message: n.message, time: n.createdAt),
        ],
      );
});

class SyncStatusNotifier extends Notifier<SyncStatus> {
  @override
  SyncStatus build() {
    final service = ref.watch(syncServiceProvider);
    final run = ref.watch(_runStateProvider).value ?? service.state;
    return SyncStatus(
      isOnline: run.isOnline,
      isSyncing: run.isSyncing,
      lastSyncedAt: run.lastSyncedAt,
      lastError: run.lastError,
      pendingCount: ref.watch(_pendingCountProvider).value ?? 0,
      failedChanges: ref.watch(_failedChangesProvider).value ?? const [],
      notices: ref.watch(_noticesProvider).value ?? const [],
    );
  }

  SyncService get _service => ref.read(syncServiceProvider);

  Future<void> syncNow() => _service.syncNow();
  Future<void> retryFailed() => _service.retryFailed();
  Future<void> discardFailed(int id) => _service.discardFailed(id);
  Future<void> dismissNotices() => _service.dismissConflicts();
}

final syncStatusProvider = NotifierProvider<SyncStatusNotifier, SyncStatus>(
  SyncStatusNotifier.new,
);
