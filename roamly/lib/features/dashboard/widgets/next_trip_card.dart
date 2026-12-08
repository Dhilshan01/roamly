// The big card at the top of the dashboard: the trip happening now (or the
// next one) with a countdown. Tapping it opens the trip.

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../domain/dashboard.dart';
import '../../../domain/models/trip.dart';

class NextTripCard extends StatelessWidget {
  const NextTripCard({super.key, required this.trip, required this.today});

  final Trip trip;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ongoing = trip.phaseOn(today) == TripPhase.ongoing;

    // e.g. "16" + "days to go", or "Day 2" + "of 5".
    final String big;
    final String small;
    if (ongoing) {
      big = 'Day ${dayOfTrip(trip, today)}';
      small = 'of ${trip.durationDays}';
    } else {
      final days = daysUntilStart(trip, today);
      big = '$days';
      small = days == 1 ? 'day to go' : 'days to go';
    }

    return Card(
      margin: EdgeInsets.zero,
      color: scheme.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/trips/${trip.id}'),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ongoing ? 'HAPPENING NOW' : 'NEXT TRIP',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onPrimaryContainer,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      trip.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${trip.destination} · '
                      '${Formatters.dateRange(trip.startDate, trip.endDate)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              // The countdown.
              Column(
                children: [
                  Text(
                    big,
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    small,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
