// ItineraryTimeline (custom component)
// ------------------------------------
// A vertical timeline: the time on the left, a dot and a connecting line in
// the middle (drawn with CustomPaint), and any widget (e.g. a stop card) on
// the right. One item can be highlighted (the current or next stop): its dot
// is larger, filled, and has a ring around it.
//
//   09:30  ●── [ Temple of the Tooth ]
//          │
//   12:00  ◉── [ Lunch at Kandy Lake ]   <- highlighted
//          │
//     –    ○── [ Evening walk ]
//
// Example:
//   ItineraryTimeline(items: [
//     TimelineItem(time: '09:30', child: StopCard(...)),
//     TimelineItem(time: '12:00', child: StopCard(...), highlighted: true),
//   ])

import 'package:material_ui/material_ui.dart';

class TimelineItem {
  const TimelineItem({
    required this.child,
    this.time,
    this.highlighted = false,
  });

  final Widget child;

  /// "HH:mm", or null for "no time".
  final String? time;
  final bool highlighted;
}

class ItineraryTimeline extends StatelessWidget {
  const ItineraryTimeline({super.key, required this.items});

  final List<TimelineItem> items;

  /// Where the dot sits, measured from the top of each row (lines it up with
  /// the first line of the card next to it).
  static const double dotY = 26;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          // IntrinsicHeight makes the painted column exactly as tall as the
          // card, so the line connects to the next row without gaps.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Time
                SizedBox(
                  width: 52,
                  child: Padding(
                    padding: const EdgeInsets.only(top: dotY - 10),
                    child: Text(
                      items[i].time ?? '–',
                      textAlign: TextAlign.right,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: items[i].highlighted
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                        fontWeight: items[i].highlighted
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
                // Dot and line
                SizedBox(
                  width: 32,
                  child: CustomPaint(
                    painter: _TimelinePainter(
                      isFirst: i == 0,
                      isLast: i == items.length - 1,
                      highlighted: items[i].highlighted,
                      hasTime: items[i].time != null,
                      lineColor: scheme.outlineVariant,
                      dotColor: scheme.primary,
                      backgroundColor: scheme.surface,
                    ),
                  ),
                ),
                // Content
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: items[i].child,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Paints one row's piece of the timeline: the line above the dot (except
/// for the first row), the line below it (except for the last row), and the dot.
class _TimelinePainter extends CustomPainter {
  _TimelinePainter({
    required this.isFirst,
    required this.isLast,
    required this.highlighted,
    required this.hasTime,
    required this.lineColor,
    required this.dotColor,
    required this.backgroundColor,
  });

  final bool isFirst;
  final bool isLast;
  final bool highlighted;
  final bool hasTime;
  final Color lineColor;
  final Color dotColor;
  final Color backgroundColor;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    const dotY = ItineraryTimeline.dotY;

    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 2;
    if (!isFirst) {
      canvas.drawLine(Offset(centerX, 0), Offset(centerX, dotY), line);
    }
    if (!isLast) {
      canvas.drawLine(
        Offset(centerX, dotY),
        Offset(centerX, size.height),
        line,
      );
    }

    final center = Offset(centerX, dotY);
    if (highlighted) {
      // A soft ring, then a large filled dot.
      canvas.drawCircle(
        center,
        12,
        Paint()..color = dotColor.withValues(alpha: 0.2),
      );
      canvas.drawCircle(center, 7, Paint()..color = dotColor);
    } else if (hasTime) {
      canvas.drawCircle(center, 5, Paint()..color = dotColor);
    } else {
      // Hollow dot for stops without a time.
      canvas.drawCircle(center, 5, Paint()..color = backgroundColor);
      canvas.drawCircle(
        center,
        5,
        Paint()
          ..color = dotColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  // Repaint only when something that changes the drawing changes.
  @override
  bool shouldRepaint(_TimelinePainter old) =>
      old.isFirst != isFirst ||
      old.isLast != isLast ||
      old.highlighted != highlighted ||
      old.hasTime != hasTime ||
      old.lineColor != lineColor ||
      old.dotColor != dotColor;
}
