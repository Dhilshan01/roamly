// The local SQLite tables, defined with drift.
//
// The five data tables MIRROR the server tables (same columns, same UUIDs),
// plus a local `sync_status` column. drift returns rows directly as our
// domain models thanks to @UseRowClass, so there is no second set of classes.
//
// Three extra tables support offline sync:
//   outbox           – changes waiting to be sent to the server (FIFO)
//   meta             – small key/value settings, e.g. the last sync time
//   conflict_notices – "this trip was changed on another device" messages

import 'package:drift/drift.dart';

import '../../core/utils/dates.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/journal_entry.dart';
import '../../domain/models/packing_item.dart';
import '../../domain/models/record_sync_status.dart';
import '../../domain/models/stop.dart';
import '../../domain/models/trip.dart';
import '../sync/outbox.dart';

/// Stores a calendar date as "YYYY-MM-DD" text, exactly like the server.
/// Text in this format also sorts correctly.
class DateOnlyConverter extends TypeConverter<DateTime, String> {
  const DateOnlyConverter();

  @override
  DateTime fromSql(String fromDb) => Dates.parseIsoDate(fromDb);

  @override
  String toSql(DateTime value) => Dates.toIsoDate(value);
}

/// The sync columns shared by every data table (a drift table mixin).
mixin SyncColumns on Table {
  IntColumn get version => integer().withDefault(const Constant(1))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  TextColumn get syncStatus => textEnum<RecordSyncStatus>()();
}

@UseRowClass(Trip, generateInsertable: true)
class Trips extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get destination => text()();
  TextColumn get startDate => text().map(const DateOnlyConverter())();
  TextColumn get endDate => text().map(const DateOnlyConverter())();
  RealColumn get budget => real().withDefault(const Constant(0))();
  TextColumn get currency => text().withDefault(const Constant('LKR'))();
  TextColumn get coverImage => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@UseRowClass(Stop, generateInsertable: true)
@TableIndex(name: 'stops_trip_idx', columns: {#tripId})
class Stops extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get tripId => text()();
  IntColumn get dayNo => integer()();
  TextColumn get title => text()();
  TextColumn get location => text().nullable()();
  RealColumn get lat => real().nullable()();
  RealColumn get lng => real().nullable()();
  TextColumn get startTime => text().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get orderIndex => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@UseRowClass(Expense, generateInsertable: true)
@TableIndex(name: 'expenses_trip_idx', columns: {#tripId})
class Expenses extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get tripId => text()();
  TextColumn get stopId => text().nullable()();
  RealColumn get amount => real()();
  TextColumn get currency => text().withDefault(const Constant('LKR'))();
  TextColumn get category => textEnum<ExpenseCategory>()();
  TextColumn get paidOn => text().map(const DateOnlyConverter())();
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@UseRowClass(JournalEntry, generateInsertable: true)
@TableIndex(name: 'journal_trip_idx', columns: {#tripId})
class JournalEntries extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get tripId => text()();
  TextColumn get stopId => text().nullable()();
  // Named `body` in Dart (Table already has a text() method), `text` in SQL.
  TextColumn get body => text().named('text')();
  TextColumn get mood => textEnum<Mood>().nullable()();
  TextColumn get photoUrl => text().nullable()();
  RealColumn get lat => real().nullable()();
  RealColumn get lng => real().nullable()();
  DateTimeColumn get entryDate => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@UseRowClass(PackingItem, generateInsertable: true)
@TableIndex(name: 'packing_trip_idx', columns: {#tripId})
class PackingItems extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get tripId => text()();
  TextColumn get name => text()();
  TextColumn get category => textEnum<PackingCategory>()();
  BoolColumn get isPacked => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Changes waiting to be pushed. The auto-increment id gives FIFO order,
/// so a trip is always created on the server before its stops.
@DataClassName('OutboxEntry')
class OutboxEntries extends Table {
  @override
  String get tableName => 'outbox';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get entity => textEnum<EntityType>()();
  TextColumn get recordId => text()();
  // The trip a child record belongs to (needed for its POST URL), null for trips.
  TextColumn get parentId => text().nullable()();
  TextColumn get operation => textEnum<OutboxOperation>()();
  TextColumn get payload => text()(); // JSON object
  IntColumn get baseVersion => integer().nullable()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  // true = rejected by the server (e.g. validation); kept and shown to the user.
  BoolColumn get failed => boolean().withDefault(const Constant(false))();
  // true while the sync engine is sending it; new edits are not merged into it.
  BoolColumn get inFlight => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
}

/// Small key/value store, e.g. lastServerTime and lastSyncedAt.
@DataClassName('MetaEntry')
class Meta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// "This trip was changed on another device; the latest version was kept."
@DataClassName('ConflictNotice')
class ConflictNotices extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get entity => textEnum<EntityType>()();
  TextColumn get recordId => text()();
  TextColumn get title => text()();
  TextColumn get message => text()();
  DateTimeColumn get createdAt => dateTime()();
}
