import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import helmet from 'helmet';
import { AppModule } from './app.module';
import type { AppContext } from './app-context';
import { AllExceptionsFilter } from './http/exception.filter';

export async function createApp(ctx: AppContext, opts: { trustProxy?: string; logger?: boolean } = {}): Promise<NestExpressApplication> {
  const app = await NestFactory.create<NestExpressApplication>(AppModule.forContext(ctx), {
    logger: opts.logger === false ? false : ['error', 'warn', 'log'],
  });
  app.useBodyParser('json', { limit: '256kb' });
  app.use(helmet());
  app.disable('x-powered-by');
  if (opts.trustProxy) {
    const n = Number(opts.trustProxy);
    app.set('trust proxy', Number.isInteger(n) ? n : opts.trustProxy);
  }
  app.useGlobalFilters(new AllExceptionsFilter());
  return app;
}
