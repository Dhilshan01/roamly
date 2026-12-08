// Database queries for expenses.

import 'package:drift/drift.dart';

import '../../../domain/models/expense.dart';
import '../../../domain/models/record_sync_status.dart';
import '../app_database.dart';
import '../tables.dart';
import 'syncable_dao.dart';

part 'expenses_dao.g.dart';

@DriftAccessor(tables: [Expenses])
class ExpensesDao extends DatabaseAccessor<AppDatabase>
    with _$ExpensesDaoMixin
    implements SyncableDao {
  ExpensesDao(super.attachedDatabase);

  /// Newest first.
  Stream<List<Expense>> watchForTrip(String tripId) =>
      (select(expenses)
            ..where((e) => e.tripId.equals(tripId) & e.deletedAt.isNull())
            ..orderBy([
              (e) => OrderingTerm.desc(e.paidOn),
              (e) => OrderingTerm.desc(e.createdAt),
            ]))
          .watch();

  /// Every expense of every trip (for the dashboard and the trips list).
  Stream<List<Expense>> watchAll() =>
      (select(expenses)..where((e) => e.deletedAt.isNull())).watch();

  Future<Expense?> findById(String id) =>
      (select(expenses)..where((e) => e.id.equals(id))).getSingleOrNull();

  Future<void> upsert(Expense expense) =>
      into(expenses).insertOnConflictUpdate(expense.toInsertable());

  @override
  Future<void> saveFromServer(
    Map<String, dynamic> json, {
    RecordSyncStatus status = RecordSyncStatus.synced,
  }) => upsert(Expense.fromJson(json).copyWith(syncStatus: status));

  @override
  Future<void> deleteForever(String id) =>
      (delete(expenses)..where((e) => e.id.equals(id))).go();

  @override
  Future<void> setVersion(String id, int version) =>
      (update(expenses)..where((e) => e.id.equals(id))).write(
        ExpensesCompanion(version: Value(version)),
      );

  @override
  Future<void> setSyncStatus(String id, RecordSyncStatus status) =>
      (update(expenses)..where((e) => e.id.equals(id))).write(
        ExpensesCompanion(syncStatus: Value(status)),
      );

  @override
  Future<String?> displayName(String id) async {
    final e = await findById(id);
    if (e == null) return null;
    return '${e.category.label} expense';
  }
}
