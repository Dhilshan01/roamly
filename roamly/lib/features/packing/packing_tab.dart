// Packing tab of the trip detail screen: a progress bar, a quick-add row and
// the checklist grouped by category.
//   - tap an item        → tick / untick it (sent to the server as a PATCH)
//   - long-press an item → rename, change category or delete
//   - swipe an item left → delete

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/packing_item.dart';
import '../../domain/models/trip.dart';
import '../../domain/packing.dart';
import '../../shared/category_styles.dart';
import '../../shared/view_models/form_view_model.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/record_sync_icon.dart';
import 'packing_providers.dart';
import 'packing_view_model.dart';
import 'widgets/edit_item_sheet.dart';
import 'widgets/quick_add_bar.dart';

class PackingTab extends ConsumerWidget {
  const PackingTab({super.key, required this.trip});

  final Trip trip;

  /// Takes the focus away from the quick-add field. Otherwise, when a dialog
  /// or sheet closes, Flutter gives the focus back and the keyboard pops up.
  void _hideKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  Future<bool> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    PackingItem item,
  ) async {
    _hideKeyboard();
    final confirmed = await confirmDialog(
      context,
      title: 'Remove "${item.name}"?',
      message: 'It will be taken off the packing list.',
      confirmLabel: 'Remove',
    );
    if (!confirmed) return false;
    final ok = await ref
        .read(packingViewModelProvider.notifier)
        .delete(item.id);
    if (ok && context.mounted) showSnack(context, 'Item removed');
    return ok;
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    PackingItem item,
  ) async {
    _hideKeyboard();
    final result = await showEditItemSheet(context, item);
    if (result == null || !context.mounted) return;
    final viewModel = ref.read(packingViewModelProvider.notifier);
    switch (result) {
      case SaveItem(:final name, :final category):
        await viewModel.edit(item, name: name, category: category);
      case DeleteItem():
        await _confirmDelete(context, ref, item);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(packingViewModelProvider);
    final viewModel = ref.read(packingViewModelProvider.notifier);

    // Errors from any action (add, toggle, edit, delete) are shown once.
    ref.listen<SaveState>(packingViewModelProvider, (_, next) {
      if (next.errorMessage != null) showSnack(context, next.errorMessage!);
    });

    return AsyncValueView(
      value: ref.watch(tripPackingProvider(trip.id)),
      data: (items) {
        final progress = PackingProgress.of(items);
        final groups = groupByCategory(items);

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ProgressHeader(progress: progress),
                    const SizedBox(height: 16),
                    QuickAddBar(
                      onAdd: (name, category) => viewModel.add(
                        tripId: trip.id,
                        name: name,
                        category: category,
                      ),
                    ),
                    if (items.isEmpty)
                      const _EmptyList()
                    else
                      for (final group in groups.entries) ...[
                        _CategoryHeader(
                          category: group.key,
                          items: group.value,
                        ),
                        for (final item in group.value)
                          Dismissible(
                            key: ValueKey(item.id),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (_) =>
                                _confirmDelete(context, ref, item),
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 24),
                              color: Theme.of(context)
                                  .colorScheme
                                  .errorContainer,
                              child: const Icon(Icons.delete_outline),
                            ),
                            child: _ItemTile(
                              item: item,
                              // Disabled while a change is being saved, so
                              // a double tap can't toggle twice.
                              onToggle: state.isSaving
                                  ? null
                                  : () => viewModel.toggle(item.id),
                              onLongPress: () => _edit(context, ref, item),
                            ),
                          ),
                      ],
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

class _ProgressHeader extends StatelessWidget {
  const _ProgressHeader({required this.progress});

  final PackingProgress progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    progress.isDone
                        ? 'All packed!'
                        : '${progress.packed} of ${progress.total} packed',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${(progress.fraction * 100).round()}%',
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Animates smoothly when an item is ticked.
            TweenAnimationBuilder<double>(
              tween: Tween(end: progress.fraction),
              duration: const Duration(milliseconds: 400),
              builder: (_, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 10,
                borderRadius: BorderRadius.circular(5),
                semanticsLabel: 'Packing progress',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({required this.category, required this.items});

  final PackingCategory category;
  final List<PackingItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final packed = items.where((i) => i.isPacked).length;
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 4),
      child: Row(
        children: [
          Icon(category.icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              category.label,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text('$packed/${items.length}', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.item,
    required this.onToggle,
    required this.onLongPress,
  });

  final PackingItem item;
  final VoidCallback? onToggle;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 0, right: 4),
      onTap: onToggle,
      onLongPress: onLongPress,
      leading: Checkbox(
        value: item.isPacked,
        onChanged: onToggle == null ? null : (_) => onToggle!(),
      ),
      title: Text(
        item.name,
        style: item.isPacked
            ? TextStyle(
                decoration: TextDecoration.lineThrough,
                color: theme.colorScheme.onSurfaceVariant,
              )
            : null,
      ),
      trailing: RecordSyncIcon(status: item.syncStatus),
    );
  }
}

class _EmptyList extends StatelessWidget {
  const _EmptyList();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(
            Icons.luggage_outlined,
            size: 56,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text('Nothing on the list yet', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Add things above. Tap an item to tick it off, hold it to edit.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
