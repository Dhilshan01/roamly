import { query } from '../../db/pool.js';
import { AppError } from '../../utils/AppError.js';

// Everything the trip dashboard needs, in one request.
// Spending only totals expenses in the trip's own currency; others are counted separately
// so the app can show "+2 expenses in other currencies" instead of adding LKR to USD.
export async function getTripSummary(userId, tripId) {
  const { rows: [trip] } = await query(
    `SELECT *, (start_date - CURRENT_DATE) AS days_until_start,
            (end_date - start_date + 1)   AS duration_days
       FROM trips WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL`,
    [tripId, userId],
  );
  if (!trip) throw new AppError(404, 'TRIP_NOT_FOUND', 'Trip not found');

  const [byCategory, other, stops, journal, packing] = await Promise.all([
    query(
      `SELECT category, SUM(amount)::float AS total, COUNT(*)::int AS count
         FROM expenses WHERE trip_id = $1 AND deleted_at IS NULL AND currency = $2
        GROUP BY category ORDER BY total DESC`,
      [tripId, trip.currency],
    ),
    query(
      `SELECT COUNT(*)::int AS count FROM expenses
        WHERE trip_id = $1 AND deleted_at IS NULL AND currency <> $2`,
      [tripId, trip.currency],
    ),
    query('SELECT COUNT(*)::int AS count FROM stops WHERE trip_id = $1 AND deleted_at IS NULL', [tripId]),
    query('SELECT COUNT(*)::int AS count FROM journal_entries WHERE trip_id = $1 AND deleted_at IS NULL', [tripId]),
    query(
      `SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE is_packed)::int AS packed
         FROM packing_items WHERE trip_id = $1 AND deleted_at IS NULL`,
      [tripId],
    ),
  ]);

  const totalSpent = byCategory.rows.reduce((sum, r) => sum + r.total, 0);
  return {
    trip,
    budget: {
      currency: trip.currency,
      total: trip.budget,
      spent: Math.round(totalSpent * 100) / 100,
      remaining: Math.round((trip.budget - totalSpent) * 100) / 100,
      byCategory: byCategory.rows,
      otherCurrencyExpenses: other.rows[0].count,
    },
    stopsCount: stops.rows[0].count,
    journalCount: journal.rows[0].count,
    packing: packing.rows[0],
  };
}
