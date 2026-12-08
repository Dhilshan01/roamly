// Itinerary rules, in plain Dart so they are easy to test:
//   - which calendar date a stop is on (trip start + day number),
//   - grouping stops into Day 1 ... Day N,
//   - which stop is happening NOW or is NEXT (highlighted in the timeline).

import 'models/stop.dart';
import 'models/trip.dart';

/// The calendar date of day [dayNo] of [trip] (day 1 = start date).
DateTime dateOfDay(Trip trip, int dayNo) => DateTime(
  trip.startDate.year,
  trip.startDate.month,
  trip.startDate.day + dayNo - 1,
);

/// When a stop starts. A stop without a time counts as the start of its day.
DateTime stopStart(Trip trip, Stop stop) {
  final day = dateOfDay(trip, stop.dayNo);
  final time = stop.startTime;
  if (time == null) return day;
  return DateTime(
    day.year,
    day.month,
    day.day,
    int.parse(time.substring(0, 2)),
    int.parse(time.substring(3, 5)),
  );
}

/// One day of the itinerary and its stops (already in time order).
class ItineraryDay {
  const ItineraryDay({
    required this.dayNo,
    required this.date,
    required this.stops,
  });

  final int dayNo;
  final DateTime date;
  final List<Stop> stops;
}

/// Day 1 ... Day N for the whole trip (empty days included, so each day gets
/// an "Add stop" button). If the trip was shortened after stops were added,
/// stops on days past the end still appear, as extra days.
List<ItineraryDay> groupByDay(Trip trip, List<Stop> stops) {
  final lastDay = stops.fold<int>(
    trip.durationDays,
    (max, s) => s.dayNo > max ? s.dayNo : max,
  );
  return [
    for (var day = 1; day <= lastDay; day++)
      ItineraryDay(
        dayNo: day,
        date: dateOfDay(trip, day),
        stops: stops.where((s) => s.dayNo == day).toList(),
      ),
  ];
}

enum StopHighlight { now, next }

class HighlightedStop {
  const HighlightedStop(this.stopId, this.kind);

  final String stopId;
  final StopHighlight kind;
}

/// The stop to highlight at [now]:
///   NOW  – the latest stop that started earlier today,
///   NEXT – otherwise, the first stop that hasn't started yet.
/// Returns null when every stop is in the past (or there are none).
/// [stops] must be in itinerary order.
HighlightedStop? findCurrentOrNextStop(
  Trip trip,
  List<Stop> stops,
  DateTime now,
) {
  Stop? current;
  for (final stop in stops) {
    final start = stopStart(trip, stop);
    final sameDay =
        start.year == now.year &&
        start.month == now.month &&
        start.day == now.day;
    if (!start.isAfter(now)) {
      if (sameDay && stop.startTime != null) current = stop;
      continue;
    }
    // The first stop still to come.
    if (current != null) return HighlightedStop(current.id, StopHighlight.now);
    return HighlightedStop(stop.id, StopHighlight.next);
  }
  if (current != null) return HighlightedStop(current.id, StopHighlight.now);
  return null;
}
