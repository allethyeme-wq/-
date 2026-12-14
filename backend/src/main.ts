import 'reflect-metadata';
import { join } from 'node:path';
import { Logger } from '@nestjs/common';
import { Pool } from 'pg';
import { createApp } from './app';
import { readFileSync } from 'node:fs';
import { buildContext } from './app-context';
import { FcmProvider, NoopProvider } from './notifications/provider';
import type { PushProvider } from './notifications/provider';
import { validateEnv } from './config/env.validation';
import { runMigrations } from './store/migrate';
import { MemoryStore } from './store/memory';
import { PostgresStore } from './store/postgres';
import type { Store } from './store/store';

async function bootstrap(): Promise<void> {
  const env = validateEnv(process.env);
  const log = new Logger('Bootstrap');
  let store: Store;
  if (env.databaseUrl) {
    const pool = new Pool({ connectionString: env.databaseUrl, max: 10 });
    const applied = await runMigrations(pool, join(__dirname, '..', 'db', 'migrations'));
    if (applied.length) log.log(`Applied migrations: ${applied.join(', ')}`);
    store = new PostgresStore(pool);
  } else {
    log.warn('DATABASE_URL is not set: using the in-memory store. Data is lost on restart (development only).');
    store = new MemoryStore();
  }
  // Push: FCM only when FCM_SERVICE_ACCOUNT_FILE points to a service-account JSON kept OUTSIDE the repository.
  let provider: PushProvider = new NoopProvider();
  const saFile = process.env.FCM_SERVICE_ACCOUNT_FILE;
  if (saFile) {
    const account = JSON.parse(readFileSync(saFile, 'utf8'));
    provider = new FcmProvider(account, (url, init) => fetch(url, init) as any);
    log.log('Push provider: FCM');
  } else {
    log.warn('FCM_SERVICE_ACCOUNT_FILE is not set: notifications use the no-op provider (nothing is delivered).');
  }
  const ctx = await buildContext(store, undefined, provider);
  const app = await createApp(ctx, { trustProxy: process.env.TRUST_PROXY });
  app.enableShutdownHooks();
  await app.listen(env.port, '0.0.0.0');
}

void bootstrap();
