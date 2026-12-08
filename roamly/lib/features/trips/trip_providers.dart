// Read-only providers for trips, shared by several screens (trips list, trip
// detail, dashboard). They all come from the LOCAL database through watch()
// streams, so they update instantly and work offline.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/repository_providers.dart';
import '../../domain/budget.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/trip.dart';

/// All trips (not deleted), soonest first.
final tripsProvider = StreamProvider<List<Trip>>(
  (ref) => ref.watch(tripRepositoryProvider).watchTrips(),
);

/// One trip by id (null when it doesn't exist or was deleted).
final tripProvider = StreamProvider.family<Trip?, String>(
  (ref, tripId) => ref.watch(tripRepositoryProvider).watchTrip(tripId),
);

/// Every expense of every trip (for budget percentages and the dashboard).
final allExpensesProvider = StreamProvider<List<Expense>>(
  (ref) => ref.watch(expenseRepositoryProvider).watchAllExpenses(),
);

/// The budget summary of one trip, computed locally.
final tripBudgetProvider = Provider.family<AsyncValue<BudgetSummary>, String>((
  ref,
  tripId,
) {
  final trip = ref.watch(tripProvider(tripId));
  final expenses = ref.watch(allExpensesProvider);
  if (trip.hasError) {
    return AsyncError(trip.error!, trip.stackTrace!);
  }
  if (expenses.hasError) {
    return AsyncError(expenses.error!, expenses.stackTrace!);
  }
  final t = trip.value;
  final list = expenses.value;
  if (t == null || list == null) return const AsyncLoading();
  return AsyncData(BudgetSummary.of(t, list));
});
