// Journal tab of the trip detail screen: the trip's entries, newest first,
// each with its mood and linked stop. The chips at the top filter by mood.
// Tap an entry to edit it; swipe it away to delete it.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../data/repositories/repository_providers.dart';
import '../../domain/models/journal_entry.dart';
import '../../domain/models/trip.dart';
import '../../shared/category_styles.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/record_sync_icon.dart';
import '../itinerary/itinerary_providers.dart';
import 'journal_providers.dart';

class JournalTab extends ConsumerStatefulWidget {
  const JournalTab({super.key, required this.trip});

  final Trip trip;

  @override
  ConsumerState<JournalTab> createState() => _JournalTabState();
}

class _JournalTabState extends ConsumerState<JournalTab> {
  Mood? _moodFilter; // null = show every entry

  void _add() => context.push('/trips/${widget.trip.id}/journal/new');

  Future<bool> _delete(JournalEntry entry) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete this entry?',
      message: 'This journal entry will be removed.',
    );
    if (!confirmed) return false;
    await ref.read(journalRepositoryProvider).deleteEntry(entry.id);
    if (mounted) showSnack(context, 'Entry deleted');
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final stops = ref.watch(tripStopsProvider(trip.id)).value ?? const [];
    final stopNames = {for (final s in stops) s.id: s.title};

    return AsyncValueView(
      value: ref.watch(tripJournalProvider(trip.id)),
      data: (entries) {
        if (entries.isEmpty) {
          return EmptyState(
            icon: Icons.auto_stories_outlined,
            title: 'No journal entries yet',
            message: 'Write down what you saw and how the day felt.',
            actionLabel: 'Write entry',
            onAction: _add,
          );
        }

        final shown = _moodFilter == null
            ? entries
            : entries.where((e) => e.mood == _moodFilter).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${entries.length} '
                            '${entries.length == 1 ? 'entry' : 'entries'}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: _add,
                          icon: const Icon(Icons.edit_note),
                          label: const Text('Write entry'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _MoodFilter(
                      selected: _moodFilter,
                      onChanged: (m) => setState(() => _moodFilter = m),
                    ),
                    const SizedBox(height: 8),
                    if (shown.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No entries with this mood.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    for (final entry in shown)
                      Dismissible(
                        key: ValueKey(entry.id),
                        direction: DismissDirection.endToStart,
                        confirmDismiss: (_) => _delete(entry),
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 24),
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.delete_outline),
                        ),
                        child: _EntryCard(
                          entry: entry,
                          stopName: stopNames[entry.stopId],
                          onTap: () => context.push(
                            '/trips/${trip.id}/journal/${entry.id}',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// "All" plus one chip per mood, scrolling sideways on small screens.
class _MoodFilter extends StatelessWidget {
  const _MoodFilter({required this.selected, required this.onChanged});

  final Mood? selected;
  final ValueChanged<Mood?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('All'),
            selected: selected == null,
            onSelected: (_) => onChanged(null),
          ),
          for (final mood in Mood.values)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: ChoiceChip(
                label: Text('${mood.emoji} ${mood.label}'),
                selected: selected == mood,
                // Tapping the selected mood again goes back to "All".
                onSelected: (on) => onChanged(on ? mood : null),
              ),
            ),
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.stopName,
    required this.onTap,
  });

  final JournalEntry entry;
  final String? stopName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final when = entry.entryDate.toLocal();
    final mood = entry.mood;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${Formatters.dayLabel(when)} · '
                      '${Formatters.hhmm(when.hour, when.minute)}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  if (mood != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: mood.color.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${mood.emoji} ${mood.label}',
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                  const SizedBox(width: 6),
                  RecordSyncIcon(status: entry.syncStatus),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                entry.body,
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium,
              ),
              if (stopName != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        stopName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
