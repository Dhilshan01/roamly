// Dashboard rules: which trip is featured and which stops come next.

import 'package:flutter_test/flutter_test.dart';
import 'package:roamly/domain/dashboard.dart';
import 'package:roamly/domain/models/record_sync_status.dart';
import 'package:roamly/domain/models/stop.dart';
import 'package:roamly/domain/models/trip.dart';

final _t = DateTime.utc(2026, 12, 1);

Trip trip(String id, DateTime start, DateTime end) => Trip(
  id: id,
  title: id,
  destination: 'Somewhere',
  startDate: start,
  endDate: end,
  budget: 1000,
  currency: 'LKR',
  version: 1,
  createdAt: _t,
  updatedAt: _t,
  syncStatus: RecordSyncStatus.synced,
);

Stop stop(String id, String tripId, int day, String? time) => Stop(
  id: id,
  tripId: tripId,
  dayNo: day,
  title: id,
  startTime: time,
  orderIndex: 0,
  version: 1,
  createdAt: _t,
  updatedAt: _t,
  syncStatus: RecordSyncStatus.synced,
);

DashboardData compute(List<Trip> trips, List<Stop> stops, DateTime now) =>
    DashboardData.compute(
      trips: trips,
      stops: stops,
      expenses: const [],
      journal: const [],
      packing: const [],
      now: now,
    );

void main() {
  final past = trip('past', DateTime(2026, 11, 1), DateTime(2026, 11, 3));
  final ongoing = trip(
    'ongoing',
    DateTime(2026, 12, 7),
    DateTime(2026, 12, 10),
  );
  final soon = trip('soon', DateTime(2026, 12, 20), DateTime(2026, 12, 22));
  final later = trip('later', DateTime(2027, 1, 5), DateTime(2027, 1, 6));
  final now = DateTime(2026, 12, 8, 12, 0); // day 2 of "ongoing"

  test('an ongoing trip is featured before upcoming ones', () {
    final data = compute([later, soon, ongoing, past], const [], now);
    expect(data.featuredTrip!.id, 'ongoing');
    expect(dayOfTrip(ongoing, now), 2);
  });

  test('otherwise the soonest upcoming trip, with a countdown', () {
    final data = compute([later, soon, past], const [], now);
    expect(data.featuredTrip!.id, 'soon');
    expect(daysUntilStart(soon, now), 12);
  });

  test('only past trips: nothing is featured', () {
    final data = compute([past], const [], now);
    expect(data.featuredTrip, isNull);
    expect(data.budget, isNull);
  });

  test('next stops: soonest first, past ones skipped, at most 3', () {
    final stops = [
      stop('yesterday', 'ongoing', 1, '10:00'), // 7 Dec: past
      stop('this morning', 'ongoing', 2, '09:00'), // already started
      stop('tonight', 'ongoing', 2, '19:00'),
      stop('all day tomorrow', 'ongoing', 3, null),
      stop('in soon', 'soon', 1, '08:00'),
      stop('in later', 'later', 1, '08:00'),
    ];
    final data = compute([ongoing, soon, later], stops, now);
    expect(data.upcomingStopCount, 4);
    expect(data.nextStops.map((s) => s.stop.id), [
      'tonight',
      'all day tomorrow',
      'in soon',
    ]);
  });
}
