// Parses req.body with a zod schema. On success req.body is replaced with the clean,
// typed result (unknown keys stripped, defaults applied). On failure the ZodError is
// thrown and the error middleware returns 400 with per-field messages.
export const validate = (schema) => (req, _res, next) => {
  req.body = schema.parse(req.body ?? {});
  next();
};
