// Budget of the featured trip: the BudgetRing plus spent / left in words.

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../domain/budget.dart';
import '../../../shared/widgets/budget_ring.dart';

class BudgetCard extends StatelessWidget {
  const BudgetCard({super.key, required this.budget});

  final BudgetSummary budget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percent = (budget.fraction * 100).round();
    final over = budget.isOverBudget && budget.total > 0;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            BudgetRing(
              fraction: budget.fraction,
              size: 120,
              semanticsLabel:
                  '$percent percent of the budget spent: '
                  '${Formatters.money(budget.spent, budget.currency)} of '
                  '${Formatters.money(budget.total, budget.currency)}',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$percent%',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text('spent', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Budget', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    Formatters.money(budget.spent, budget.currency),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'of ${Formatters.money(budget.total, budget.currency)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    over
                        ? '${Formatters.money(-budget.remaining, budget.currency)} over budget'
                        : '${Formatters.money(budget.remaining, budget.currency)} left',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: over ? theme.colorScheme.error : null,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
