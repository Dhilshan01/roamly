// Four small numbers: trips, upcoming stops, journal entries and how much of
// the featured trip is packed. Two per row on phones, four on wide screens.

import 'package:material_ui/material_ui.dart';

import '../../../domain/dashboard.dart';

class QuickStats extends StatelessWidget {
  const QuickStats({super.key, required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final packing = data.packing;
    final tiles = [
      _StatTile(
        icon: Icons.luggage_outlined,
        value: '${data.tripCount}',
        label: data.tripCount == 1 ? 'Trip' : 'Trips',
      ),
      _StatTile(
        icon: Icons.place_outlined,
        value: '${data.upcomingStopCount}',
        label: 'Upcoming stops',
      ),
      _StatTile(
        icon: Icons.auto_stories_outlined,
        value: '${data.journalCount}',
        label: 'Journal entries',
      ),
      _StatTile(
        icon: Icons.checklist,
        value: packing == null || packing.total == 0
            ? '–'
            : '${packing.packed}/${packing.total}',
        label: 'Packed',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final perRow = constraints.maxWidth >= 560 ? 4 : 2;
        const gap = 12.0;
        final width = (constraints.maxWidth - gap * (perRow - 1)) / perRow;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final tile in tiles) SizedBox(width: width, child: tile),
          ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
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
