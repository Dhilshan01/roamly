// Home tab: a greeting, the trip happening now (or the next one) with a
// countdown, its budget (BudgetRing), quick stats and the next 3 stops.
// Everything comes from the local database (see dashboard_providers.dart),
// so the dashboard works offline. Pull down to sync now.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/dates.dart';
import '../../data/sync/sync_status.dart';
import '../../domain/dashboard.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/offline_banner.dart';
import '../../shared/widgets/sync_status_badge.dart';
import '../auth/auth_notifier.dart';
import 'dashboard_providers.dart';
import 'widgets/budget_card.dart';
import 'widgets/next_stops_card.dart';
import 'widgets/next_trip_card.dart';
import 'widgets/quick_stats.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static String _greeting(DateTime now) {
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).value?.user;
    final firstName = user == null ? '' : user.name.split(' ').first;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Roamly'),
        actions: const [SyncStatusBadge(), SizedBox(width: 8)],
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: AsyncValueView(
              value: ref.watch(dashboardProvider),
              data: (data) => RefreshIndicator(
                onRefresh: () =>
                    ref.read(syncStatusProvider.notifier).syncNow(),
                child: ListView(
                  // Always scrollable, so pull-to-refresh works even when
                  // the content is short.
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1000),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              firstName.isEmpty
                                  ? '${_greeting(DateTime.now())}!'
                                  : '${_greeting(DateTime.now())}, $firstName',
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 16),
                            _DashboardBody(data: data),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final trip = data.featuredTrip;
    if (data.tripCount == 0) {
      return EmptyState(
        icon: Icons.flight_takeoff,
        title: 'Plan your first trip',
        message: 'Add a trip to see your countdown, budget and plans here.',
        actionLabel: 'Add trip',
        onAction: () => context.push('/trips/new'),
      );
    }

    const gap = SizedBox(height: 16);
    final today = Dates.today();
    final tripSection = <Widget>[
      if (trip != null)
        NextTripCard(trip: trip, today: today)
      else
        _NoUpcomingTrip(onAdd: () => context.push('/trips/new')),
      if (data.budget != null) ...[gap, BudgetCard(budget: data.budget!)],
    ];
    final detailSection = <Widget>[
      QuickStats(data: data),
      gap,
      NextStopsCard(stops: data.nextStops),
    ];

    // Wide screens (tablets, landscape): two columns side by side.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 840) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: tripSection,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: detailSection,
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...tripSection, gap, ...detailSection],
        );
      },
    );
  }
}

/// Shown when every trip is in the past.
class _NoUpcomingTrip extends StatelessWidget {
  const _NoUpcomingTrip({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: const Icon(Icons.flight_takeoff),
        title: const Text('No upcoming trips'),
        subtitle: const Text('Where to next?'),
        trailing: FilledButton.tonal(
          onPressed: onAdd,
          child: const Text('Add trip'),
        ),
      ),
    );
  }
}
