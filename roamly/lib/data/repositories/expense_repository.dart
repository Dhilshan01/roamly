// ExpenseRepository: expenses of a trip. Same pattern as TripRepository.

import '../../core/errors/app_exception.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/record_sync_status.dart';
import '../sync/outbox.dart';
import 'local_first_repository.dart';

class ExpenseRepository extends LocalFirstRepository {
  ExpenseRepository(super.db, {required super.onLocalChange});

  Stream<List<Expense>> watchExpenses(String tripId) =>
      db.expensesDao.watchForTrip(tripId);

  Stream<List<Expense>> watchAllExpenses() => db.expensesDao.watchAll();

  Future<Expense> createExpense({
    required String tripId,
    required double amount,
    required String currency,
    required ExpenseCategory category,
    required DateTime paidOn,
    String? stopId,
    String? note,
  }) async {
    final time = now();
    final expense = Expense(
      id: newId(),
      tripId: tripId,
      stopId: stopId,
      amount: amount,
      currency: currency,
      category: category,
      paidOn: paidOn,
      note: note,
      version: 1,
      createdAt: time,
      updatedAt: time,
      syncStatus: RecordSyncStatus.pending,
    );
    await saveAndQueue(
      writeLocal: () => db.expensesDao.upsert(expense),
      entity: EntityType.expense,
      recordId: expense.id,
      parentId: tripId,
      operation: OutboxOperation.create,
      payload: expense.toJson(),
    );
    return expense;
  }

  Future<void> updateExpense(Expense edited) async {
    final current = await db.expensesDao.findById(edited.id);
    if (current == null || current.deletedAt != null) {
      throw const AppException(
        AppErrorType.notFound,
        'This expense no longer exists.',
      );
    }
    final expense = edited.copyWith(
      version: current.version,
      updatedAt: now(),
      syncStatus: RecordSyncStatus.pending,
    );
    await saveAndQueue(
      writeLocal: () => db.expensesDao.upsert(expense),
      entity: EntityType.expense,
      recordId: expense.id,
      parentId: expense.tripId,
      operation: OutboxOperation.update,
      payload: expense.toJson(),
      baseVersion: current.version,
    );
  }

  Future<void> deleteExpense(String id) async {
    final current = await db.expensesDao.findById(id);
    if (current == null) return;
    await saveAndQueue(
      writeLocal: () => db.expensesDao.upsert(
        current.copyWith(
          deletedAt: () => now(),
          syncStatus: RecordSyncStatus.pending,
        ),
      ),
      entity: EntityType.expense,
      recordId: id,
      parentId: current.tripId,
      operation: OutboxOperation.delete,
      baseVersion: current.version,
      onCancelledOut: () => db.expensesDao.deleteForever(id),
    );
  }
}
