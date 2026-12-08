// What the dashboard shows, computed LOCALLY from the database rows (so it
// works offline and updates the moment anything changes). Plain Dart, no
// Flutter, so it is easy to unit-test.

import '../core/utils/dates.dart';
import 'budget.dart';
import 'itinerary.dart';
import 'models/expense.dart';
import 'models/journal_entry.dart';
import 'models/packing_item.dart';
import 'models/stop.dart';
import 'models/trip.dart';
import 'packing.dart';

/// A stop together with its trip and its start time (for "Next stops").
class UpcomingStop {
  const UpcomingStop({
    required this.stop,
    required this.trip,
    required this.start,
  });

  final Stop stop;
  final Trip trip;
  final DateTime start;
}

class DashboardData {
  const DashboardData({
    required this.featuredTrip,
    required this.budget,
    required this.packing,
    required this.tripCount,
    required this.upcomingStopCount,
    required this.journalCount,
    required this.nextStops,
  });

  /// The trip happening now, or else the next upcoming one (null if none).
  final Trip? featuredTrip;

  /// Budget and packing progress of [featuredTrip].
  final BudgetSummary? budget;
  final PackingProgress? packing;

  final int tripCount;
  final int upcomingStopCount; // stops that haven't started yet, all trips
  final int journalCount;

  /// The next 3 stops, across all trips.
  final List<UpcomingStop> nextStops;

  factory DashboardData.compute({
    required List<Trip> trips,
    required List<Stop> stops,
    required List<Expense> expenses,
    required List<JournalEntry> journal,
    required List<PackingItem> packing,
    required DateTime now,
  }) {
    final today = Dates.dateOnly(now);

    // An ongoing trip wins; otherwise the upcoming trip that starts first.
    Trip? featured;
    for (final phase in [TripPhase.ongoing, TripPhase.upcoming]) {
      final candidates = trips.where((t) => t.phaseOn(today) == phase).toList()
        ..sort((a, b) => a.startDate.compareTo(b.startDate));
      if (candidates.isNotEmpty) {
        featured = candidates.first;
        break;
      }
    }

    // Every stop that hasn't started yet, soonest first.
    final tripsById = {for (final t in trips) t.id: t};
    final upcoming = <UpcomingStop>[];
    for (final stop in stops) {
      final trip = tripsById[stop.tripId];
      if (trip == null) continue; // its trip was deleted
      final start = stopStart(trip, stop);
      // A stop without a time counts as "all day": keep it for the whole day.
      final stillToCome = stop.startTime == null
          ? !start.isBefore(today)
          : start.isAfter(now);
      if (stillToCome) {
        upcoming.add(UpcomingStop(stop: stop, trip: trip, start: start));
      }
    }
    upcoming.sort((a, b) => a.start.compareTo(b.start));

    return DashboardData(
      featuredTrip: featured,
      budget: featured == null ? null : BudgetSummary.of(featured, expenses),
      packing: featured == null
          ? null
          : PackingProgress.of(packing.where((p) => p.tripId == featured!.id)),
      tripCount: trips.length,
      upcomingStopCount: upcoming.length,
      journalCount: journal.length,
      nextStops: upcoming.take(3).toList(),
    );
  }
}

/// Days from [today] until [trip] starts (0 = today, negative = started).
int daysUntilStart(Trip trip, DateTime today) =>
    Dates.daysBetween(Dates.dateOnly(today), trip.startDate);

/// Which day of [trip] [today] is (1 = first day).
int dayOfTrip(Trip trip, DateTime today) =>
    Dates.daysBetween(trip.startDate, Dates.dateOnly(today)) + 1;
