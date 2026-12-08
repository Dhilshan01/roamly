// The top of the Expenses tab: spent vs budget, what is left, and how the
// spending splits across categories (simple horizontal bars).

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../domain/budget.dart';
import '../../../domain/models/expense.dart';
import '../../../shared/category_styles.dart';

class BudgetSummaryCard extends StatelessWidget {
  const BudgetSummaryCard({super.key, required this.budget});

  final BudgetSummary budget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final over = budget.isOverBudget && budget.total > 0;
    final barColor = budget.fraction >= 1
        ? scheme.error
        : budget.fraction >= 0.75
        ? Colors.amber.shade700
        : scheme.primary;

    // Biggest category first.
    final categories = budget.byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Spent', style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                text: Formatters.money(budget.spent, budget.currency),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: over ? scheme.error : null,
                ),
                children: [
                  if (budget.total > 0)
                    TextSpan(
                      text:
                          '  of ${Formatters.money(budget.total, budget.currency)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (budget.total > 0) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: budget.fraction.clamp(0, 1),
                  minHeight: 8,
                  color: barColor,
                  semanticsLabel: 'Budget used',
                  semanticsValue: '${(budget.fraction * 100).round()} percent',
                ),
              ),
              const SizedBox(height: 6),
              Text(
                over
                    ? 'Over budget by '
                          '${Formatters.money(-budget.remaining, budget.currency)}'
                    : '${Formatters.money(budget.remaining, budget.currency)} left',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: over ? scheme.error : scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (budget.otherCurrencyCount > 0) ...[
              const SizedBox(height: 4),
              Text(
                '+${budget.otherCurrencyCount} expense'
                '${budget.otherCurrencyCount == 1 ? '' : 's'} in other '
                'currencies (not included)',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (categories.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('By category', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              for (final entry in categories)
                _CategoryBar(
                  category: entry.key,
                  amount: entry.value,
                  share: budget.spent == 0 ? 0 : entry.value / budget.spent,
                  currency: budget.currency,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One horizontal bar: icon, name, a bar as long as its share, and the amount.
class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.category,
    required this.amount,
    required this.share,
    required this.currency,
  });

  final ExpenseCategory category;
  final double amount;
  final double share; // 0..1 of the total spent
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label:
          '${category.label}: ${Formatters.money(amount, currency)}, '
          '${(share * 100).round()} percent',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(category.icon, size: 18, color: category.color),
            const SizedBox(width: 8),
            SizedBox(
              width: 96,
              child: Text(
                category.label,
                style: theme.textTheme.bodySmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: share,
                  minHeight: 10,
                  color: category.color,
                  backgroundColor: category.color.withValues(alpha: 0.12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              Formatters.money(amount, currency),
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
