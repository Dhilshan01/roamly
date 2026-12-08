import { Router } from 'express';
import { z } from 'zod';
import { validate } from '../../middleware/validate.js';
import { createRepository } from './resource.repository.js';
import { AppError } from '../../utils/AppError.js';

// Builds two routers for a resource:
//   collection – GET / (list, ?q= search) and POST / (create)
//                mounted at /trips or /trips/:tripId/<resource>
//   item       – GET, PUT, PATCH, DELETE /:id
//                mounted at /trips or /<resource>
export function createResourceRouters(config) {
  const repo = createRepository(config);

  // Create: all required fields; the client may send its own UUID (for offline-created records)
  const createSchema = config.schema.extend({ id: z.string().uuid().optional() });
  // Update: any subset of fields, plus the version the client last saw (for conflict detection).
  // The .default() values are removed first: in zod 4 a default still applies inside .partial(),
  // so a PATCH of { is_packed } would otherwise also reset category to 'other' (and a partial
  // trip/expense update would reset currency to 'LKR'). A field that is not sent stays unchanged.
  const fieldsWithoutDefaults = Object.fromEntries(
    Object.entries(config.schema.shape).map(([key, field]) => [
      key,
      field instanceof z.ZodDefault ? field.unwrap() : field,
    ]),
  );
  const updateSchema = z.object(fieldsWithoutDefaults).partial().extend({
    version: z.number({ required_error: 'version is required for updates' }).int().min(1),
  });

  const collection = Router({ mergeParams: true });

  collection.get('/', async (req, res) => {
    const search = typeof req.query.q === 'string' ? req.query.q.trim() : undefined;
    const data = await repo.list(req.user.id, { parentId: req.params.tripId, search });
    res.json({ data });
  });

  collection.post('/', validate(createSchema), async (req, res) => {
    const { row, created } = await repo.create(req.user.id, req.body, req.params.tripId);
    res.status(created ? 201 : 200).json({ data: row });
  });

  const item = Router();

  item.get('/:id', async (req, res) => {
    res.json({ data: await repo.get(req.user.id, req.params.id) });
  });

  const update = async (req, res) => {
    res.json({ data: await repo.update(req.user.id, req.params.id, req.body) });
  };
  item.put('/:id', validate(updateSchema), update);
  item.patch('/:id', validate(updateSchema), update);

  item.delete('/:id', async (req, res) => {
    let version;
    if (req.query.version !== undefined) {
      version = Number(req.query.version);
      if (!Number.isInteger(version) || version < 1) {
        throw new AppError(400, 'INVALID_VERSION', 'version must be a positive integer');
      }
    }
    res.json({ data: await repo.remove(req.user.id, req.params.id, version) });
  });

  return { collection, item, repo };
}
