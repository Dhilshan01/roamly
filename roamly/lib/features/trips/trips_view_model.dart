// View model for the Trips list: the search text, the selected filter chip,
// and the resulting list of trips (each with its budget use).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/dates.dart';
import '../../data/repositories/repository_providers.dart';
import '../../data/sync/sync_status.dart';
import '../../domain/budget.dart';
import '../../domain/models/trip.dart';
import 'trip_providers.dart';

enum TripFilter {
  all('All'),
  upcoming('Upcoming'),
  ongoing('Ongoing'),
  past('Past');

  const TripFilter(this.label);
  final String label;
}

/// What the user typed and which chip is selected.
class TripListQuery {
  const TripListQuery({this.search = '', this.filter = TripFilter.all});

  final String search;
  final TripFilter filter;
}

/// One row of the list.
class TripListItem {
  const TripListItem({required this.trip, required this.budget});

  final Trip trip;
  final BudgetSummary budget;
}

class TripsViewModel extends Notifier<TripListQuery> {
  @override
  TripListQuery build() => const TripListQuery();

  void setSearch(String text) =>
      state = TripListQuery(search: text, filter: state.filter);

  void setFilter(TripFilter filter) =>
      state = TripListQuery(search: state.search, filter: filter);

  /// Pull-to-refresh: run a sync now (works offline too: it just fails
  /// quietly and the status badge shows "Offline").
  Future<void> refresh() => ref.read(syncStatusProvider.notifier).syncNow();

  Future<void> deleteTrip(String id) =>
      ref.read(tripRepositoryProvider).deleteTrip(id);
}

final tripsViewModelProvider = NotifierProvider<TripsViewModel, TripListQuery>(
  TripsViewModel.new,
);

/// The trips to show: filtered by the chip and the search text.
/// Upcoming/ongoing trips are listed soonest first, past trips newest first.
final visibleTripsProvider = Provider<AsyncValue<List<TripListItem>>>((ref) {
  final query = ref.watch(tripsViewModelProvider);
  final tripsValue = ref.watch(tripsProvider);
  final expenses = ref.watch(allExpensesProvider).value ?? const [];

  return tripsValue.whenData((trips) {
    final today = Dates.today();
    final search = query.search.trim().toLowerCase();

    final matches = trips.where((trip) {
      final phase = trip.phaseOn(today);
      final phaseOk = switch (query.filter) {
        TripFilter.all => true,
        TripFilter.upcoming => phase == TripPhase.upcoming,
        TripFilter.ongoing => phase == TripPhase.ongoing,
        TripFilter.past => phase == TripPhase.past,
      };
      final searchOk =
          search.isEmpty ||
          trip.title.toLowerCase().contains(search) ||
          trip.destination.toLowerCase().contains(search);
      return phaseOk && searchOk;
    }).toList();

    if (query.filter == TripFilter.past) {
      matches.sort((a, b) => b.startDate.compareTo(a.startDate));
    }

    return [
      for (final trip in matches)
        TripListItem(trip: trip, budget: BudgetSummary.of(trip, expenses)),
    ];
  });
});
