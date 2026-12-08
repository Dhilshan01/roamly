// BudgetRing (custom component)
// -----------------------------
// A ring that fills up as the budget is spent, drawn with a CustomPainter.
//   - teal (the theme's primary colour) below 75 %
//   - amber from 75 %
//   - red from 100 % (over budget)
// The ring animates from its old value to the new one, and its colour
// changes with it, so adding an expense visibly "fills" the ring.
//
// Example:
//   BudgetRing(fraction: 0.42, size: 140, child: Text('42%'))

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class BudgetRing extends StatelessWidget {
  const BudgetRing({
    super.key,
    required this.fraction,
    this.size = 140,
    this.strokeWidth = 14,
    this.child,
    this.semanticsLabel,
  });

  /// Share of the budget spent (0.5 = 50 %). Values above 1 mean over budget.
  final double fraction;
  final double size;
  final double strokeWidth;

  /// Shown in the middle of the ring (e.g. the percentage).
  final Widget? child;

  /// What a screen reader says, e.g. "42 percent of the budget spent".
  final String? semanticsLabel;

  /// The colour for a fraction. Also used by the budget bars elsewhere, so
  /// the warning colours are the same in the whole app.
  static Color colorFor(ColorScheme scheme, double fraction) {
    if (fraction >= 1) return scheme.error;
    if (fraction >= 0.75) return Colors.amber.shade700;
    return scheme.primary;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final percent = (fraction * 100).round();

    return Semantics(
      label: semanticsLabel ?? '$percent percent of the budget spent',
      // The child's text would be read twice otherwise.
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        // Tween(end: x) starts from the previous end value when x changes,
        // so the ring animates from where it was (from 0 the first time).
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: fraction),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => CustomPaint(
            painter: _RingPainter(
              fraction: value,
              color: colorFor(scheme, value),
              trackColor: scheme.surfaceContainerHighest,
              strokeWidth: strokeWidth,
            ),
            child: child,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.fraction,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  final double fraction;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    // The circle sits inside the box, with room for the stroke.
    final rect = Rect.fromLTWH(
      strokeWidth / 2,
      strokeWidth / 2,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawArc(rect, 0, 2 * math.pi, false, track);

    if (fraction <= 0) return;
    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    // Starts at the top (-90°) and goes clockwise; a full ring at 100 %+.
    final sweep = 2 * math.pi * fraction.clamp(0.0, 1.0);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, arc);
  }

  // Only repaint when something that is drawn has changed.
  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.strokeWidth != strokeWidth;
}
