import { Router } from 'express';
import { requireAuth } from './middleware/auth.js';
import authRoutes from './modules/auth/auth.routes.js';
import syncRoutes from './modules/sync/sync.routes.js';
import { resources } from './modules/resources/resources.config.js';
import { createResourceRouters } from './modules/resources/resource.router.js';
import { getTripSummary } from './modules/trips/summary.service.js';

const api = Router();

// Public
api.use('/auth', authRoutes);

// Everything below needs a valid JWT
api.use(requireAuth);

// Trips: /trips, /trips/:id, /trips/:id/summary
const trips = createResourceRouters(resources.trips);
api.get('/trips/:id/summary', async (req, res) => {
  res.json({ data: await getTripSummary(req.user.id, req.params.id) });
});
api.use('/trips', trips.collection);
api.use('/trips', trips.item);

// Trip children: list/create under the trip, read/update/delete by their own id
//   GET/POST          /trips/:tripId/stops
//   GET/PUT/PATCH/DEL /stops/:id
for (const name of ['stops', 'expenses', 'journal', 'packing']) {
  const { collection, item } = createResourceRouters(resources[name]);
  api.use(`/trips/:tripId/${name}`, collection);
  api.use(`/${name}`, item);
}

api.use('/sync', syncRoutes);

export default api;
