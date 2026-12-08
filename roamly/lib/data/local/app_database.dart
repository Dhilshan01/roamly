// The local SQLite database (drift). It is the SOURCE OF TRUTH for the UI:
// screens read from it through watch() streams, so they work the same online
// and offline. The sync engine keeps it in step with the server.

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The generated part file (app_database.g.dart) uses these model types.
import '../../domain/models/expense.dart';
import '../../domain/models/journal_entry.dart';
import '../../domain/models/packing_item.dart';
import '../../domain/models/record_sync_status.dart';
import '../../domain/models/stop.dart';
import '../../domain/models/trip.dart';
import '../sync/outbox.dart';
import 'daos/expenses_dao.dart';
import 'daos/journal_dao.dart';
import 'daos/meta_dao.dart';
import 'daos/outbox_dao.dart';
import 'daos/packing_dao.dart';
import 'daos/stops_dao.dart';
import 'daos/syncable_dao.dart';
import 'daos/trips_dao.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Trips,
    Stops,
    Expenses,
    JournalEntries,
    PackingItems,
    OutboxEntries,
    Meta,
    ConflictNotices,
  ],
  daos: [
    TripsDao,
    StopsDao,
    ExpensesDao,
    JournalDao,
    PackingDao,
    OutboxDao,
    MetaDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// [executor] decides WHERE the data lives: a file on the phone in the app,
  /// or NativeDatabase.memory() in tests.
  AppDatabase(super.executor);

  /// Opens (or creates) roamly.sqlite in the app's documents folder.
  factory AppDatabase.onDevice() => AppDatabase(driftDatabase(name: 'roamly'));

  // Increase this and add a migration when the tables change.
  @override
  int get schemaVersion => 1;

  /// The DAO for one entity type, used by the sync engine.
  SyncableDao daoFor(EntityType entity) => switch (entity) {
    EntityType.trip => tripsDao,
    EntityType.stop => stopsDao,
    EntityType.expense => expensesDao,
    EntityType.journal => journalDao,
    EntityType.packing => packingDao,
  };

  /// The user has read the conflict notices: remove them and the warning
  /// icons (sync_status = conflict) on the affected records.
  Future<void> dismissConflicts() => transaction(() async {
    await metaDao.clearNotices();
    final List<TableInfo> tables = [
      trips,
      stops,
      expenses,
      journalEntries,
      packingItems,
    ];
    for (final table in tables) {
      await customUpdate(
        'UPDATE ${table.actualTableName} SET sync_status = ? '
        'WHERE sync_status = ?',
        variables: [
          Variable.withString(RecordSyncStatus.synced.name),
          Variable.withString(RecordSyncStatus.conflict.name),
        ],
        updates: {table},
      );
    }
  });

  /// Deletes every row of every table (used on logout, so the next user
  /// doesn't see this user's data).
  Future<void> clearAllData() => transaction(() async {
    for (final table in allTables) {
      await delete(table).go();
    }
  });
}

/// The app's single database. A provider, so tests can override it with an
/// in-memory database.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.onDevice();
  ref.onDispose(db.close);
  return db;
});
