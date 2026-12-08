// Trip detail (/trips/:tripId): a header with the trip's key facts, edit and
// delete actions, and four tabs: Itinerary | Expenses | Journal | Packing.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/dates.dart';
import '../../core/utils/formatters.dart';
import '../../data/repositories/repository_providers.dart';
import '../../domain/models/trip.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/record_sync_icon.dart';
import '../expenses/expenses_tab.dart';
import '../itinerary/itinerary_tab.dart';
import '../journal/journal_tab.dart';
import 'trip_providers.dart';

class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen({super.key, required this.tripId});

  final String tripId;

  Future<void> _delete(BuildContext context, WidgetRef ref, Trip trip) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete "${trip.title}"?',
      message:
          'Its itinerary, expenses, journal and packing list will be '
          'deleted too.',
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(tripRepositoryProvider).deleteTrip(trip.id);
    if (!context.mounted) return;
    showSnack(context, 'Trip deleted');
    context.go('/trips');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncValueView(
      value: ref.watch(tripProvider(tripId)),
      data: (trip) {
        if (trip == null) {
          // Deleted (here or on another device and then synced).
          return Scaffold(
            appBar: AppBar(),
            body: EmptyState(
              icon: Icons.travel_explore,
              title: 'Trip not found',
              message: 'It may have been deleted.',
              actionLabel: 'Back to trips',
              onAction: () => context.go('/trips'),
            ),
          );
        }
        return DefaultTabController(
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              title: Text(trip.title, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  tooltip: 'Edit trip',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => context.push('/trips/${trip.id}/edit'),
                ),
                IconButton(
                  tooltip: 'Delete trip',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(context, ref, trip),
                ),
              ],
            ),
            body: Column(
              children: [
                _TripHeader(trip: trip),
                const TabBar(
                  tabs: [
                    Tab(icon: Icon(Icons.route_outlined), text: 'Itinerary'),
                    Tab(icon: Icon(Icons.payments_outlined), text: 'Expenses'),
                    Tab(icon: Icon(Icons.menu_book_outlined), text: 'Journal'),
                    Tab(icon: Icon(Icons.checklist), text: 'Packing'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      ItineraryTab(trip: trip),
                      ExpensesTab(trip: trip),
                      JournalTab(trip: trip),
                      const _ComingSoon('Packing'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Destination, dates, length, countdown and sync state.
class _TripHeader extends StatelessWidget {
  const _TripHeader({required this.trip});

  final Trip trip;

  String _countdown() {
    final today = Dates.today();
    return switch (trip.phaseOn(today)) {
      TripPhase.upcoming => () {
        final days = Dates.daysBetween(today, trip.startDate);
        return days == 1 ? 'Starts tomorrow' : 'Starts in $days days';
      }(),
      TripPhase.ongoing =>
        'Day ${Dates.daysBetween(trip.startDate, today) + 1} '
            'of ${trip.durationDays}',
      TripPhase.past => 'Finished',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.place_outlined, size: 18, color: muted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        trip.destination,
                        style: theme.textTheme.titleSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${Formatters.dateRange(trip.startDate, trip.endDate)}  ·  '
                  '${trip.durationDays} ${trip.durationDays == 1 ? 'day' : 'days'}'
                  '  ·  ${_countdown()}',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
          ),
          RecordSyncIcon(status: trip.syncStatus, showSynced: true),
        ],
      ),
    );
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon(this.name);

  final String name;

  @override
  Widget build(BuildContext context) =>
      Center(child: Text('$name coming soon'));
}
