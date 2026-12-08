// The dashboard's data: five local database streams combined into one
// DashboardData. Because every input is a stream, the dashboard updates by
// itself whenever a trip, stop, expense, entry or packing item changes
// (locally or through a sync).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/dashboard.dart';
import '../itinerary/itinerary_providers.dart';
import '../journal/journal_providers.dart';
import '../packing/packing_providers.dart';
import '../trips/trip_providers.dart';

final dashboardProvider = Provider<AsyncValue<DashboardData>>((ref) {
  final inputs = [
    ref.watch(tripsProvider),
    ref.watch(allStopsProvider),
    ref.watch(allExpensesProvider),
    ref.watch(allJournalProvider),
    ref.watch(allPackingProvider),
  ];

  // Show the first error, or keep loading until every stream has a value.
  for (final input in inputs) {
    if (input.hasError) return AsyncError(input.error!, input.stackTrace!);
  }
  if (inputs.any((input) => !input.hasValue)) return const AsyncLoading();

  return AsyncData(
    DashboardData.compute(
      trips: ref.watch(tripsProvider).requireValue,
      stops: ref.watch(allStopsProvider).requireValue,
      expenses: ref.watch(allExpensesProvider).requireValue,
      journal: ref.watch(allJournalProvider).requireValue,
      packing: ref.watch(allPackingProvider).requireValue,
      now: DateTime.now(),
    ),
  );
});
