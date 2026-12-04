import { Router } from 'express';
import { validate } from '../../middleware/validate.js';
import { requireAuth } from '../../middleware/auth.js';
import { registerSchema, loginSchema } from './auth.schema.js';
import * as auth from './auth.service.js';

const router = Router();

router.post('/register', validate(registerSchema), async (req, res) => {
  res.status(201).json({ data: await auth.register(req.body) });
});

router.post('/login', validate(loginSchema), async (req, res) => {
  res.json({ data: await auth.login(req.body) });
});

router.get('/me', requireAuth, async (req, res) => {
  res.json({ data: await auth.me(req.user.id) });
});

export default router;
