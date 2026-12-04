import { randomUUID } from 'node:crypto';
import { query } from '../../db/pool.js';
import { AppError } from '../../utils/AppError.js';

// Generic data-access layer shared by trips, stops, expenses, journal entries and packing items.
// Table and column names come from resources.config.js (never from the request), so building
// them into SQL is safe; every value goes through $n parameters.
export function createRepository({ table, schema, parentKey, orderBy, searchColumns = [], cascadeTo = [] }) {
  const columns = Object.keys(schema.shape);

  async function findOwned(userId, id, { includeDeleted = false } = {}) {
    const { rows } = await query(
      `SELECT * FROM ${table} WHERE id = $1 AND user_id = $2 ${includeDeleted ? '' : 'AND deleted_at IS NULL'}`,
      [id, userId],
    );
    return rows[0] ?? null;
  }

  async function assertTripOwned(userId, tripId) {
    const { rowCount } = await query(
      'SELECT 1 FROM trips WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL',
      [tripId, userId],
    );
    if (!rowCount) throw new AppError(404, 'TRIP_NOT_FOUND', 'Trip not found');
  }

  // Called when an update/delete matched no row: either the record doesn't exist,
  // or the client's version is stale (someone changed it since the client last synced).
  async function conflictOrNotFound(userId, id) {
    const current = await findOwned(userId, id, { includeDeleted: true });
    if (!current) throw new AppError(404, 'NOT_FOUND', 'Record not found');
    throw new AppError(409, 'VERSION_CONFLICT', 'This record was changed on another device', { current });
  }

  return {
    columns,

    async list(userId, { parentId, search } = {}) {
      const params = [userId];
      const where = ['user_id = $1', 'deleted_at IS NULL'];
      if (parentKey) {
        await assertTripOwned(userId, parentId);
        params.push(parentId);
        where.push(`${parentKey} = $${params.length}`);
      }
      if (search && searchColumns.length) {
        params.push(`%${search}%`);
        where.push(`(${searchColumns.map((c) => `${c}::text ILIKE $${params.length}`).join(' OR ')})`);
      }
      const { rows } = await query(`SELECT * FROM ${table} WHERE ${where.join(' AND ')} ORDER BY ${orderBy}`, params);
      return rows;
    },

    async get(userId, id) {
      const row = await findOwned(userId, id);
      if (!row) throw new AppError(404, 'NOT_FOUND', 'Record not found');
      return row;
    },

    // The phone may send its own UUID. If the same create is retried (e.g. the response was lost
    // while offline sync was running), ON CONFLICT makes it idempotent: we return the existing row
    // instead of creating a duplicate.
    async create(userId, data, parentId) {
      if (parentKey) await assertTripOwned(userId, parentId);
      const id = data.id ?? randomUUID();
      const fields = columns.filter((c) => data[c] !== undefined);
      const insertCols = ['id', 'user_id', ...(parentKey ? [parentKey] : []), ...fields];
      const values = [id, userId, ...(parentKey ? [parentId] : []), ...fields.map((f) => data[f])];
      const placeholders = values.map((_, i) => `$${i + 1}`).join(', ');

      const { rows } = await query(
        `INSERT INTO ${table} (${insertCols.join(', ')}) VALUES (${placeholders})
         ON CONFLICT (id) DO NOTHING RETURNING *`,
        values,
      );
      if (rows[0]) return { row: rows[0], created: true };

      const existing = await findOwned(userId, id, { includeDeleted: true });
      if (existing) return { row: existing, created: false };
      throw new AppError(409, 'ID_CONFLICT', 'A record with this id already exists');
    },

    // Optimistic locking: the update only applies if the row is still at the version the client saw.
    async update(userId, id, { version, ...data }) {
      const fields = columns.filter((c) => data[c] !== undefined);
      if (!fields.length) throw new AppError(400, 'NO_FIELDS', 'No fields to update');

      const sets = fields.map((f, i) => `${f} = $${i + 1}`).join(', ');
      const n = fields.length;
      const { rows } = await query(
        `UPDATE ${table} SET ${sets}, version = version + 1, updated_at = now()
         WHERE id = $${n + 1} AND user_id = $${n + 2} AND version = $${n + 3} AND deleted_at IS NULL
         RETURNING *`,
        [...fields.map((f) => data[f]), id, userId, version],
      );
      return rows[0] ?? conflictOrNotFound(userId, id);
    },

    // Soft delete. `version` is optional: if given, the delete is rejected when the record
    // changed since the client saw it. Deleting an already-deleted record succeeds (idempotent retry).
    async remove(userId, id, version) {
      const params = [id, userId];
      let versionClause = '';
      if (version !== undefined) {
        params.push(version);
        versionClause = 'AND version = $3';
      }
      const { rows } = await query(
        `UPDATE ${table} SET deleted_at = now(), updated_at = now(), version = version + 1
         WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL ${versionClause}
         RETURNING *`,
        params,
      );
      const deleted = rows[0];
      if (!deleted) {
        const current = await findOwned(userId, id, { includeDeleted: true });
        if (current?.deleted_at) return current;
        return conflictOrNotFound(userId, id);
      }

      // Soft-delete children too, so they also show up as deleted in /sync/changes
      for (const child of cascadeTo) {
        await query(
          `UPDATE ${child} SET deleted_at = now(), updated_at = now(), version = version + 1
           WHERE trip_id = $1 AND user_id = $2 AND deleted_at IS NULL`,
          [id, userId],
        );
      }
      return deleted;
    },
  };
}
