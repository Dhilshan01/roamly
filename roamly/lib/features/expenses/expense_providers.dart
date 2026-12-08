// Read-only providers for expenses (from the local database).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/repository_providers.dart';
import '../../domain/models/expense.dart';

/// The expenses of one trip, newest first.
final tripExpensesProvider = StreamProvider.family<List<Expense>, String>(
  (ref, tripId) => ref.watch(expenseRepositoryProvider).watchExpenses(tripId),
);
