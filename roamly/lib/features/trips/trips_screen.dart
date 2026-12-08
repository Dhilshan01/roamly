// Trips list (/trips): search, filter chips, pull-to-refresh (= sync),
// swipe-to-delete with confirmation, and a button to add a trip.
// All data comes from the local database, so it works offline.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/trip.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/sync_status_badge.dart';
import 'trips_view_model.dart';
import 'widgets/trip_card.dart';

class TripsScreen extends ConsumerStatefulWidget {
  const TripsScreen({super.key});

  @override
  ConsumerState<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends ConsumerState<TripsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Asks first; returns true if the trip was deleted.
  Future<bool> _confirmAndDelete(Trip trip) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete "${trip.title}"?',
      message:
          'Its itinerary, expenses, journal and packing list will be '
          'deleted too.',
    );
    if (!confirmed) return false;
    await ref.read(tripsViewModelProvider.notifier).deleteTrip(trip.id);
    if (mounted) showSnack(context, 'Trip deleted');
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(tripsViewModelProvider);
    final viewModel = ref.read(tripsViewModelProvider.notifier);
    final trips = ref.watch(visibleTripsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My trips'),
        actions: const [SyncStatusBadge()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/trips/new'),
        icon: const Icon(Icons.add),
        label: const Text('New trip'),
        tooltip: 'Add a trip',
      ),
      body: Column(
        children: [
          // ---- Search ----
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _search,
              onChanged: viewModel.setSearch,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search by title or destination',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.search.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          viewModel.setSearch('');
                        },
                      ),
              ),
            ),
          ),

          // ---- Filter chips ----
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                for (final filter in TripFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(filter.label),
                      selected: query.filter == filter,
                      onSelected: (_) => viewModel.setFilter(filter),
                    ),
                  ),
              ],
            ),
          ),

          // ---- The list ----
          Expanded(
            child: RefreshIndicator(
              onRefresh: viewModel.refresh,
              child: AsyncValueView(
                value: trips,
                data: (items) {
                  if (items.isEmpty) {
                    return _ScrollableEmpty(
                      child:
                          query.search.isEmpty && query.filter == TripFilter.all
                          ? EmptyState(
                              icon: Icons.luggage_outlined,
                              title: 'No trips yet',
                              message:
                                  'Plan your first adventure. It is saved on '
                                  'your phone, even offline.',
                              actionLabel: 'Add trip',
                              onAction: () => context.push('/trips/new'),
                            )
                          : const EmptyState(
                              icon: Icons.search_off,
                              title: 'No matching trips',
                              message: 'Try another search or filter.',
                            ),
                    );
                  }
                  return ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final item = items[i];
                      final trip = item.trip;
                      return Center(
                        // Cards don't stretch across a tablet screen.
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Dismissible(
                            key: ValueKey(trip.id),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (_) => _confirmAndDelete(trip),
                            background: const _DeleteBackground(),
                            child: TripCard(
                              trip: trip,
                              budget: item.budget,
                              onTap: () => context.go('/trips/${trip.id}'),
                              onEdit: () =>
                                  context.push('/trips/${trip.id}/edit'),
                              onDelete: () => _confirmAndDelete(trip),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// RefreshIndicator needs something scrollable, even when the list is empty.
class _ScrollableEmpty extends StatelessWidget {
  const _ScrollableEmpty({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [SizedBox(height: constraints.maxHeight, child: child)],
      ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 24),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
    );
  }
}
