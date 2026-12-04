import { ZodError } from 'zod';
import { AppError } from '../utils/AppError.js';

// Every error response has the same shape, so the Flutter client can parse it in one place:
// { "error": { "code": "VALIDATION_ERROR", "message": "...", "details": ... } }
const send = (res, status, code, message, details) =>
  res.status(status).json({ error: { code, message, ...(details !== undefined && { details }) } });

// PostgreSQL error codes that are really bad client input, not server faults
const PG_ERRORS = {
  '23505': [409, 'DUPLICATE', 'A record with this value already exists'],
  '23503': [400, 'INVALID_REFERENCE', 'Referenced record does not exist'],
  '23514': [400, 'CONSTRAINT_FAILED', 'A value breaks a data rule'],
  '22P02': [400, 'INVALID_FORMAT', 'A value has an invalid format (e.g. a malformed id)'],
};

export function notFound(req, res) {
  send(res, 404, 'ROUTE_NOT_FOUND', `${req.method} ${req.originalUrl} does not exist`);
}

// eslint-disable-next-line no-unused-vars
export function errorHandler(err, _req, res, _next) {
  if (err instanceof ZodError) {
    const details = err.issues.map((i) => ({ field: i.path.join('.'), message: i.message }));
    return send(res, 400, 'VALIDATION_ERROR', 'Some fields are invalid', details);
  }
  if (err instanceof AppError) {
    return send(res, err.status, err.code, err.message, err.details);
  }
  if (err.type === 'entity.parse.failed') {
    return send(res, 400, 'INVALID_JSON', 'Request body is not valid JSON');
  }
  if (err.code && PG_ERRORS[err.code]) {
    const [status, code, message] = PG_ERRORS[err.code];
    return send(res, status, code, message, err.constraint ? { constraint: err.constraint } : undefined);
  }
  console.error(err);
  return send(res, 500, 'INTERNAL_ERROR', 'Something went wrong on the server');
}
