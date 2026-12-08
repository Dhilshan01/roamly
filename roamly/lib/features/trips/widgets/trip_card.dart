// One trip in the Trips list: title, destination, dates, number of days,
// how much of the budget is used, and the record's sync state.

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/dates.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/budget.dart';
import '../../../domain/models/trip.dart';
import '../../../shared/widgets/record_sync_icon.dart';

class TripCard extends StatelessWidget {
  const TripCard({
    super.key,
    required this.trip,
    required this.budget,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final Trip trip;
  final BudgetSummary budget;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final phase = trip.phaseOn(Dates.today());
    final percent = (budget.fraction * 100).round();
    final barColor = budget.fraction >= 1
        ? scheme.error
        : budget.fraction >= 0.75
        ? Colors.amber.shade700
        : scheme.primary;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      trip.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  RecordSyncIcon(status: trip.syncStatus),
                  PopupMenuButton<String>(
                    tooltip: 'Trip options',
                    onSelected: (value) =>
                        value == 'edit' ? onEdit() : onDelete(),
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                          leading: Icon(Icons.edit_outlined),
                          title: Text('Edit'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          leading: Icon(Icons.delete_outline),
                          title: Text('Delete'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              _IconText(icon: Icons.place_outlined, text: trip.destination),
              const SizedBox(height: 4),
              _IconText(
                icon: Icons.date_range_outlined,
                text:
                    '${Formatters.dateRange(trip.startDate, trip.endDate)}'
                    '  ·  ${trip.durationDays} '
                    '${trip.durationDays == 1 ? 'day' : 'days'}',
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Row(
                  children: [
                    _PhaseChip(phase: phase),
                    const SizedBox(width: 12),
                    Expanded(
                      child: budget.total <= 0
                          ? Text(
                              'No budget set',
                              style: theme.textTheme.bodySmall,
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$percent% of '
                                  '${Formatters.money(budget.total, budget.currency)} used',
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: budget.fraction.clamp(0, 1),
                                    minHeight: 6,
                                    color: barColor,
                                    semanticsLabel: 'Budget used',
                                    semanticsValue: '$percent percent',
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconText extends StatelessWidget {
  const _IconText({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _PhaseChip extends StatelessWidget {
  const _PhaseChip({required this.phase});

  final TripPhase phase;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (String label, Color background, Color foreground) = switch (phase) {
      TripPhase.upcoming => (
        'Upcoming',
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      TripPhase.ongoing => (
        'Ongoing',
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      TripPhase.past => (
        'Past',
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
