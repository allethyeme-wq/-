import { ArgumentsHost, Catch, HttpException, Logger } from '@nestjs/common';
import type { ExceptionFilter } from '@nestjs/common';
import { AppError } from '../common/errors';

/** One JSON error shape for everything: { error: { code, message, details? } }. */
@Catch()
export class AllExceptionsFilter implements ExceptionFilter {
  private readonly log = new Logger('Http');

  catch(err: any, host: ArgumentsHost): void {
    const res = host.switchToHttp().getResponse();
    let status = 500;
    let code = 'internal_error';
    let message = 'Internal server error';
    let details: unknown;

    if (err instanceof AppError) {
      status = err.status;
      code = err.code;
      message = err.message;
      details = err.details;
      if (status === 429 && (err.details as any)?.retryAfterSec) res.setHeader('Retry-After', String((err.details as any).retryAfterSec));
    } else if (err instanceof HttpException) {
      status = err.getStatus();
      code = status === 404 ? 'not_found' : status === 405 ? 'method_not_allowed' : 'bad_request';
      message = status === 404 ? 'Not found' : err.message;
    } else if (typeof err?.status === 'number' && err.status >= 400 && err.status < 500) {
      // body-parser errors (invalid JSON, payload too large, ...)
      status = err.status;
      code = status === 413 ? 'payload_too_large' : 'bad_request';
      message = status === 413 ? 'Request body too large' : 'Malformed request';
    } else {
      this.log.error(err?.stack ?? String(err));
    }
    res.status(status).json({ error: { code, message, ...(details === undefined ? {} : { details }) } });
  }
}
