// Itinerary tab of the trip detail screen: the trip's stops grouped by day
// (Day 1 ... Day N), each day drawn with the ItineraryTimeline component.
// Tap a stop to edit it; each day has its own "Add stop" button.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../domain/itinerary.dart';
import '../../domain/models/trip.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/itinerary_timeline.dart';
import 'itinerary_providers.dart';
import 'widgets/stop_card.dart';

class ItineraryTab extends ConsumerWidget {
  const ItineraryTab({super.key, required this.trip});

  final Trip trip;

  void _addStop(BuildContext context, int dayNo) =>
      context.push('/trips/${trip.id}/stops/new?day=$dayNo');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncValueView(
      value: ref.watch(tripStopsProvider(trip.id)),
      data: (stops) {
        if (stops.isEmpty) {
          return EmptyState(
            icon: Icons.route_outlined,
            title: 'No stops planned',
            message: 'Add the places you want to visit, day by day.',
            actionLabel: 'Add first stop',
            onAction: () => _addStop(context, 1),
          );
        }

        final days = groupByDay(trip, stops);
        final highlight = findCurrentOrNextStop(trip, stops, DateTime.now());

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(8, 8, 16, 32),
          itemCount: days.length,
          itemBuilder: (context, i) {
            final day = days[i];
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: _DaySection(
                  day: day,
                  isExtraDay: day.dayNo > trip.durationDays,
                  highlight: highlight,
                  onAdd: () => _addStop(context, day.dayNo),
                  onTapStop: (stopId) =>
                      context.push('/trips/${trip.id}/stops/$stopId'),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _DaySection extends StatelessWidget {
  const _DaySection({
    required this.day,
    required this.isExtraDay,
    required this.highlight,
    required this.onAdd,
    required this.onTapStop,
  });

  final ItineraryDay day;
  final bool isExtraDay;
  final HighlightedStop? highlight;
  final VoidCallback onAdd;
  final void Function(String stopId) onTapStop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, top: 8),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: 'Day ${day.dayNo}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    children: [
                      TextSpan(
                        text: isExtraDay
                            ? '  ·  after the trip ends'
                            : '  ·  ${Formatters.dayLabel(day.date)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add stop'),
              ),
            ],
          ),
        ),
        if (day.stops.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(92, 0, 0, 12),
            child: Text(
              'Nothing planned yet',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          ItineraryTimeline(
            items: [
              for (final stop in day.stops)
                TimelineItem(
                  time: stop.startTime,
                  highlighted: highlight?.stopId == stop.id,
                  child: StopCard(
                    stop: stop,
                    highlight: highlight?.stopId == stop.id
                        ? highlight!.kind
                        : null,
                    onTap: () => onTapStop(stop.id),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
