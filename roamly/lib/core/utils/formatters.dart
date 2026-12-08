// Formatting of dates, times and money for display, in one place so the
// whole app looks consistent. Uses the intl package.

import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  /// 24 Dec 2026
  static String date(DateTime d) => DateFormat('d MMM yyyy').format(d);

  /// Tue, 24 Dec
  static String dayLabel(DateTime d) => DateFormat('EEE, d MMM').format(d);

  /// 24 – 28 Dec 2026, or 30 Dec 2026 – 2 Jan 2027 across years.
  static String dateRange(DateTime start, DateTime end) {
    if (start.year != end.year) return '${date(start)} – ${date(end)}';
    if (start.month != end.month) {
      return '${DateFormat('d MMM').format(start)} – ${date(end)}';
    }
    return '${start.day} – ${date(end)}';
  }

  /// LKR 60,000 or LKR 1,250.50 (decimals only when needed).
  static String money(double amount, String currency) {
    final hasCents = (amount * 100).round() % 100 != 0;
    return NumberFormat.currency(
      symbol: '$currency ',
      decimalDigits: hasCents ? 2 : 0,
    ).format(amount);
  }

  /// "just now", "5 min ago", "3 h ago", "yesterday", or a date.
  static String relative(DateTime time, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(time);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays == 1) return 'yesterday';
    return date(time.toLocal());
  }

  /// Converts hours and minutes to "HH:mm" (the backend's start_time format).
  static String hhmm(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}
