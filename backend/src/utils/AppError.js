// An expected, client-facing error. The error middleware turns it into
// { error: { code, message, details } } with the given HTTP status.
export class AppError extends Error {
  constructor(status, code, message, details) {
    super(message);
    this.status = status;
    this.code = code;
    this.details = details;
  }
}
