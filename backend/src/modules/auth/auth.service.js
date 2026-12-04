import bcrypt from 'bcryptjs';
import { query } from '../../db/pool.js';
import { signToken } from '../../middleware/auth.js';
import { AppError } from '../../utils/AppError.js';

const publicUser = ({ id, name, email, created_at }) => ({ id, name, email, created_at });

export async function register({ name, email, password }) {
  const existing = await query('SELECT 1 FROM users WHERE email = $1', [email]);
  if (existing.rowCount) throw new AppError(409, 'EMAIL_TAKEN', 'An account with this email already exists');

  const hash = await bcrypt.hash(password, 10);
  const { rows } = await query(
    'INSERT INTO users (name, email, password_hash) VALUES ($1, $2, $3) RETURNING *',
    [name, email, hash],
  );
  return { user: publicUser(rows[0]), token: signToken(rows[0]) };
}

export async function login({ email, password }) {
  const { rows } = await query('SELECT * FROM users WHERE email = $1', [email]);
  const user = rows[0];
  // Same message for "no such user" and "wrong password" so attackers can't probe for emails
  if (!user || !(await bcrypt.compare(password, user.password_hash))) {
    throw new AppError(401, 'INVALID_CREDENTIALS', 'Email or password is incorrect');
  }
  return { user: publicUser(user), token: signToken(user) };
}

export async function me(userId) {
  const { rows } = await query('SELECT * FROM users WHERE id = $1', [userId]);
  if (!rows[0]) throw new AppError(404, 'USER_NOT_FOUND', 'User no longer exists');
  return publicUser(rows[0]);
}
