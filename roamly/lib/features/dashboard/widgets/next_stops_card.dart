// The next 3 itinerary stops across all trips. Tapping one opens its trip.

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../domain/dashboard.dart';

class NextStopsCard extends StatelessWidget {
  const NextStopsCard({super.key, required this.stops});

  final List<UpcomingStop> stops;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Next stops', style: theme.textTheme.titleMedium),
            ),
            if (stops.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Text(
                  'No stops planned yet. Open a trip and add some to its '
                  'itinerary.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            for (final item in stops)
              ListTile(
                onTap: () => context.push('/trips/${item.trip.id}'),
                leading: CircleAvatar(
                  backgroundColor: theme.colorScheme.secondaryContainer,
                  child: Icon(
                    Icons.place_outlined,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
                title: Text(
                  item.stop.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${Formatters.dayLabel(item.start)}'
                  '${item.stop.startTime == null ? '' : ' · ${item.stop.startTime}'}'
                  ' · ${item.trip.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
              ),
          ],
        ),
      ),
    );
  }
}
