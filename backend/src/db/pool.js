import pg from 'pg';
import { env } from '../config/env.js';

// Return DATE columns as plain "YYYY-MM-DD" strings. The default turns them into JS Dates
// at local midnight, which shifts the day when the server and phone are in different timezones.
pg.types.setTypeParser(1082, (v) => v);
// Return NUMERIC as a number instead of a string, so Flutter receives `"amount": 1500.5`.
pg.types.setTypeParser(1700, (v) => parseFloat(v));

export const pool = new pg.Pool({
  connectionString: env.databaseUrl,
  ssl: env.dbSsl ? { rejectUnauthorized: false } : false,
});

export const query = (text, params) => pool.query(text, params);
