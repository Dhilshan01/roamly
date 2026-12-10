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
