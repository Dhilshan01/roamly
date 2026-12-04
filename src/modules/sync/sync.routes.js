import { Router } from 'express';
import { query } from '../../db/pool.js';
import { AppError } from '../../utils/AppError.js';
import { resources } from '../resources/resources.config.js';

const router = Router();

// GET /api/sync/changes?since=<ISO timestamp>
// Returns every record (including soft-deleted ones) changed after `since`, grouped by resource,
// plus `serverTime`. The app stores serverTime and sends it as `since` next time.
// Using the SERVER's clock (not the phone's) avoids missing changes when the phone clock is wrong.
router.get('/changes', async (req, res) => {
  let since = new Date(0); // no `since` = first sync, send everything
  if (req.query.since) {
    since = new Date(req.query.since);
    if (Number.isNaN(since.getTime())) {
      throw new AppError(400, 'INVALID_SINCE', 'since must be an ISO-8601 timestamp');
    }
  }

  const { rows: [{ now }] } = await query('SELECT now() AS now');
  const changes = {};
  for (const [name, { table }] of Object.entries(resources)) {
    const { rows } = await query(
      `SELECT * FROM ${table}
        WHERE user_id = $1 AND updated_at > $2 AND updated_at <= $3
        ORDER BY updated_at`,
      [req.user.id, since, now],
    );
    changes[name] = rows;
  }

  res.json({ data: { serverTime: now, changes } });
});

export default router;
