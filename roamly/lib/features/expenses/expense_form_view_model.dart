// View model for the expense form (create, edit, delete).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/repository_providers.dart';
import '../../domain/models/expense.dart';
import '../../shared/view_models/form_view_model.dart';

class ExpenseFormViewModel extends FormViewModel {
  Future<bool> save({
    required String tripId,
    Expense? existing,
    required double amount,
    required String currency,
    required ExpenseCategory category,
    required DateTime paidOn,
    required String? stopId,
    required String note,
  }) {
    final repo = ref.read(expenseRepositoryProvider);
    final cleanNote = note.trim().isEmpty ? null : note.trim();

    return runSave(() async {
      if (existing == null) {
        await repo.createExpense(
          tripId: tripId,
          amount: amount,
          currency: currency,
          category: category,
          paidOn: paidOn,
          stopId: stopId,
          note: cleanNote,
        );
      } else {
        await repo.updateExpense(
          existing.copyWith(
            amount: amount,
            currency: currency,
            category: category,
            paidOn: paidOn,
            stopId: () => stopId,
            note: () => cleanNote,
          ),
        );
      }
    });
  }

  Future<bool> delete(String id) =>
      runSave(() => ref.read(expenseRepositoryProvider).deleteExpense(id));
}

final expenseFormViewModelProvider =
    NotifierProvider.autoDispose<ExpenseFormViewModel, SaveState>(
      ExpenseFormViewModel.new,
    );
