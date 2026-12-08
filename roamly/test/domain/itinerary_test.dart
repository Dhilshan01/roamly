// Itinerary rules: grouping by day and the "now / next" highlight.

import 'package:flutter_test/flutter_test.dart';
import 'package:roamly/domain/itinerary.dart';
import 'package:roamly/domain/models/record_sync_status.dart';
import 'package:roamly/domain/models/stop.dart';
import 'package:roamly/domain/models/trip.dart';

final _t = DateTime.utc(2026, 12, 1);

final trip = Trip(
  id: 't1',
  title: 'Kandy',
  destination: 'Kandy',
  startDate: DateTime(2026, 12, 24),
  endDate: DateTime(2026, 12, 26), // 3 days
  budget: 0,
  currency: 'LKR',
  version: 1,
  createdAt: _t,
  updatedAt: _t,
  syncStatus: RecordSyncStatus.synced,
);

Stop stop(String id, int day, String? time) => Stop(
  id: id,
  tripId: 't1',
  dayNo: day,
  title: id,
  startTime: time,
  orderIndex: 0,
  version: 1,
  createdAt: _t,
  updatedAt: _t,
  syncStatus: RecordSyncStatus.synced,
);

void main() {
  final stops = [
    stop('a', 1, '09:00'),
    stop('b', 1, '13:00'),
    stop('c', 2, '10:00'),
  ];

  test('groupByDay returns every day of the trip, empty ones included', () {
    final days = groupByDay(trip, stops);
    expect(days.map((d) => d.dayNo), [1, 2, 3]);
    expect(days[0].stops.map((s) => s.id), ['a', 'b']);
    expect(days[2].stops, isEmpty);
    expect(days[1].date, DateTime(2026, 12, 25));
  });

  test('before the trip, the first stop is NEXT', () {
    final h = findCurrentOrNextStop(trip, stops, DateTime(2026, 12, 20));
    expect(h!.stopId, 'a');
    expect(h.kind, StopHighlight.next);
  });

  test('between two stops on the same day, the earlier one is NOW', () {
    final h = findCurrentOrNextStop(trip, stops, DateTime(2026, 12, 24, 11));
    expect(h!.stopId, 'a');
    expect(h.kind, StopHighlight.now);
  });

  test('after the last stop of a day, the next day\'s first stop is NEXT', () {
    final h = findCurrentOrNextStop(trip, stops, DateTime(2026, 12, 24, 23));
    // 13:00 stop "b" is still "now" on its own day until midnight.
    expect(h!.stopId, 'b');
    final tomorrow = findCurrentOrNextStop(
      trip,
      stops,
      DateTime(2026, 12, 25, 8),
    );
    expect(tomorrow!.stopId, 'c');
    expect(tomorrow.kind, StopHighlight.next);
  });

  test('after the trip nothing is highlighted', () {
    expect(findCurrentOrNextStop(trip, stops, DateTime(2027, 1, 5)), isNull);
  });
}
