import 'reflect-metadata';
import { join } from 'node:path';
import { Pool } from 'pg';
import { createAdmin } from './auth/service';
import { systemClock } from './common/clock';
import { runMigrations } from './store/migrate';
import { PostgresStore } from './store/postgres';

// Usage:
//   node dist/cli.js migrate
//   ADMIN_USERNAME=... ADMIN_PASSWORD=... node dist/cli.js create-admin
// The password is read from the environment (never from argv/history) and is never logged.
async function main(): Promise<void> {
  const cmd = process.argv[2];
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error('DATABASE_URL is required');
  const pool = new Pool({ connectionString: url, max: 2 });
  try {
    if (cmd === 'migrate') {
      const applied = await runMigrations(pool, join(__dirname, '..', 'db', 'migrations'));
      console.log(applied.length ? `Applied: ${applied.join(', ')}` : 'Database is up to date');
    } else if (cmd === 'create-admin') {
      const username = process.env.ADMIN_USERNAME;
      const password = process.env.ADMIN_PASSWORD;
      if (!username || !password) throw new Error('ADMIN_USERNAME and ADMIN_PASSWORD are required');
      await runMigrations(pool, join(__dirname, '..', 'db', 'migrations'));
      const a = await createAdmin(new PostgresStore(pool), { username, password }, systemClock);
      console.log(`Created admin "${a.username}" with permissions: ${a.permissions.join(', ')}`);
    } else {
      throw new Error('Unknown command. Use: migrate | create-admin');
    }
  } finally {
    await pool.end();
  }
}

main().catch((e) => {
  console.error(e instanceof Error ? e.message : e);
  process.exit(1);
});
