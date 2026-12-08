// Small date helpers used by models, view models and widgets.
//
// Trips, stops and expenses use CALENDAR DATES ("2026-12-24"), not moments in
// time. We keep them as local-midnight DateTime values and send them to the
// API as "YYYY-MM-DD" text, exactly like the backend's DATE columns, so a
// timezone difference can never shift a trip by a day.

class Dates {
  Dates._();

  /// Today's date with the time removed.
  static DateTime today() => dateOnly(DateTime.now());

  /// Removes the time part: 2026-12-24 15:30 -> 2026-12-24 00:00.
  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// "YYYY-MM-DD", the format the backend expects for DATE fields.
  static String toIsoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Parses "YYYY-MM-DD" (or a full timestamp) into a local date.
  static DateTime parseIsoDate(String value) {
    final parts = value.substring(0, 10).split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  /// Whole days from [from] to [to]. Uses UTC internally, so a daylight-saving
  /// change (a 23-hour day) can't make the result one day short.
  static int daysBetween(DateTime from, DateTime to) {
    final a = DateTime.utc(from.year, from.month, from.day);
    final b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }
}
