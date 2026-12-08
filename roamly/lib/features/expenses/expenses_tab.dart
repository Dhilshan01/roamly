// Expenses tab of the trip detail screen: total vs budget and a category
// breakdown at the top, then every expense grouped by date (newest first).
// Tap an expense to edit it; swipe it away to delete it.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../data/repositories/repository_providers.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/trip.dart';
import '../../shared/category_styles.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/record_sync_icon.dart';
import '../itinerary/itinerary_providers.dart';
import '../trips/trip_providers.dart';
import 'expense_providers.dart';
import 'widgets/budget_summary_card.dart';

class ExpensesTab extends ConsumerWidget {
  const ExpensesTab({super.key, required this.trip});

  final Trip trip;

  void _add(BuildContext context) =>
      context.push('/trips/${trip.id}/expenses/new');

  Future<bool> _delete(
    BuildContext context,
    WidgetRef ref,
    Expense expense,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete this expense?',
      message:
          '${Formatters.money(expense.amount, expense.currency)} '
          '(${expense.category.label}) will be removed.',
    );
    if (!confirmed) return false;
    await ref.read(expenseRepositoryProvider).deleteExpense(expense.id);
    if (context.mounted) showSnack(context, 'Expense deleted');
    return true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budget = ref.watch(tripBudgetProvider(trip.id));
    // Stop names, for "linked to Temple of the Tooth".
    final stops = ref.watch(tripStopsProvider(trip.id)).value ?? const [];
    final stopNames = {for (final s in stops) s.id: s.title};

    return AsyncValueView(
      value: ref.watch(tripExpensesProvider(trip.id)),
      data: (expenses) {
        if (expenses.isEmpty) {
          return EmptyState(
            icon: Icons.payments_outlined,
            title: 'No expenses yet',
            message: 'Track what you spend and see it against your budget.',
            actionLabel: 'Add expense',
            onAction: () => _add(context),
          );
        }

        // Group by date. The list is already newest first.
        final groups = <DateTime, List<Expense>>{};
        for (final e in expenses) {
          groups.putIfAbsent(e.paidOn, () => []).add(e);
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (budget.value != null)
                      BudgetSummaryCard(budget: budget.value!),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.tonalIcon(
                        onPressed: () => _add(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Add expense'),
                      ),
                    ),
                    for (final group in groups.entries) ...[
                      _DateHeader(date: group.key, expenses: group.value),
                      for (final expense in group.value)
                        Dismissible(
                          key: ValueKey(expense.id),
                          direction: DismissDirection.endToStart,
                          confirmDismiss: (_) => _delete(context, ref, expense),
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 24),
                            color: Theme.of(context).colorScheme.errorContainer,
                            child: const Icon(Icons.delete_outline),
                          ),
                          child: _ExpenseTile(
                            expense: expense,
                            stopName: stopNames[expense.stopId],
                            onTap: () => context.push(
                              '/trips/${trip.id}/expenses/${expense.id}',
                            ),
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

/// "Thu, 25 Dec" and the day's total (per currency).
class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.date, required this.expenses});

  final DateTime date;
  final List<Expense> expenses;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = <String, double>{};
    for (final e in expenses) {
      totals[e.currency] = (totals[e.currency] ?? 0) + e.amount;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              Formatters.dayLabel(date),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text(
            totals.entries
                .map((t) => Formatters.money(t.value, t.key))
                .join(' + '),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({
    required this.expense,
    required this.stopName,
    required this.onTap,
  });

  final Expense expense;
  final String? stopName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      expense.category.label,
      ?stopName, // only added when the expense is linked to a stop
    ].join(' · ');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      onTap: onTap,
      leading: CategoryAvatar(
        icon: expense.category.icon,
        color: expense.category.color,
      ),
      title: Text(
        expense.note ?? expense.category.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RecordSyncIcon(status: expense.syncStatus),
          const SizedBox(width: 6),
          Text(
            Formatters.money(expense.amount, expense.currency),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
