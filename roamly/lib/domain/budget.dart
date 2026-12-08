// Budget maths for one trip, computed LOCALLY from the expenses in the
// database (so it works offline). Same rules as the backend's
// /trips/:id/summary: only expenses in the trip's own currency are added up;
// the others are counted separately (we never add LKR to USD).

import 'models/expense.dart';
import 'models/trip.dart';

class BudgetSummary {
  const BudgetSummary({
    required this.currency,
    required this.total,
    required this.spent,
    required this.byCategory,
    required this.otherCurrencyCount,
  });

  /// Adds up [expenses] of [trip] (expenses of other trips are ignored).
  factory BudgetSummary.of(Trip trip, Iterable<Expense> expenses) {
    var spent = 0.0;
    var otherCurrency = 0;
    final byCategory = <ExpenseCategory, double>{};
    for (final e in expenses) {
      if (e.tripId != trip.id) continue;
      if (e.currency != trip.currency) {
        otherCurrency++;
        continue;
      }
      spent += e.amount;
      byCategory[e.category] = (byCategory[e.category] ?? 0) + e.amount;
    }
    return BudgetSummary(
      currency: trip.currency,
      total: trip.budget,
      spent: spent,
      byCategory: byCategory,
      otherCurrencyCount: otherCurrency,
    );
  }

  final String currency;
  final double total; // the trip budget
  final double spent;
  final Map<ExpenseCategory, double> byCategory;
  final int otherCurrencyCount;

  double get remaining => total - spent;

  /// Share of the budget spent: 0.5 = 50 %. Can be above 1 (over budget).
  /// With no budget (0) any spending counts as "over".
  double get fraction {
    if (total <= 0) return spent > 0 ? 1.01 : 0;
    return spent / total;
  }

  bool get isOverBudget => spent > total;
}
