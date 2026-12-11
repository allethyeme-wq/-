// Plain classes only (no parameter properties / enums) so these modules can be
// unit-tested directly with Node's built-in TypeScript support.

export class AppError extends Error {
  status: number;
  code: string;
  details: unknown;

  constructor(status: number, code: string, message: string, details?: unknown) {
    super(message);
    this.name = 'AppError';
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

export const badRequest = (message: string, details?: unknown): AppError =>
  new AppError(400, 'bad_request', message, details);
export const unauthorized = (message = 'Authentication required', code = 'unauthorized'): AppError =>
  new AppError(401, code, message);
export const forbidden = (message = 'Not allowed'): AppError => new AppError(403, 'forbidden', message);
export const notFound = (message = 'Not found'): AppError => new AppError(404, 'not_found', message);
export const conflict = (message: string, details?: unknown): AppError =>
  new AppError(409, 'conflict', message, details);
export const tooManyRequests = (retryAfterSec: number): AppError =>
  new AppError(429, 'rate_limited', 'Too many requests', { retryAfterSec });
