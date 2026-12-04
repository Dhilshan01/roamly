import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import morgan from 'morgan';
import { env } from './config/env.js';
import api from './routes.js';
import { notFound, errorHandler } from './middleware/error.js';

// Express 5 forwards errors thrown in async handlers to errorHandler automatically,
// so route handlers don't need try/catch.
export function createApp() {
  const app = express();

  app.use(helmet());
  app.use(cors());
  app.use(express.json({ limit: '1mb' }));
  if (env.nodeEnv !== 'test') app.use(morgan('dev'));

  app.get('/health', (_req, res) => res.json({ status: 'ok', time: new Date().toISOString() }));
  app.use('/api', api);

  app.use(notFound);
  app.use(errorHandler);
  return app;
}
