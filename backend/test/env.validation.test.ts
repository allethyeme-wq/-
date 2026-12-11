import test from 'node:test';
import assert from 'node:assert/strict';
import { validateEnv } from '../src/config/env.validation.ts';

test('defaults are safe for local development', () => {
  const env = validateEnv({});
  assert.equal(env.nodeEnv, 'development');
  assert.equal(env.port, 3000);
  assert.equal(env.databaseUrl, undefined);
  assert.equal(env.jwtSecret, undefined);
});

test('rejects an invalid port and NODE_ENV', () => {
  assert.throws(() => validateEnv({ PORT: '99999' }), /PORT/);
  assert.throws(() => validateEnv({ PORT: 'abc' }), /PORT/);
  assert.throws(() => validateEnv({ NODE_ENV: 'staging' }), /NODE_ENV/);
});

test('rejects malformed DATABASE_URL and short JWT secret', () => {
  assert.throws(() => validateEnv({ DATABASE_URL: 'mysql://x' }), /DATABASE_URL/);
  assert.throws(() => validateEnv({ JWT_SECRET: 'short' }), /JWT_SECRET/);
});

test('production requires database and secret', () => {
  assert.throws(() => validateEnv({ NODE_ENV: 'production' }), /DATABASE_URL is required/);
  const ok = validateEnv({
    NODE_ENV: 'production',
    DATABASE_URL: 'postgres://u:p@db:5432/mishkat',
    JWT_SECRET: 'x'.repeat(40),
  });
  assert.equal(ok.nodeEnv, 'production');
});

test('empty strings are treated as unset', () => {
  const env = validateEnv({ DATABASE_URL: '', JWT_SECRET: '' });
  assert.equal(env.databaseUrl, undefined);
  assert.equal(env.jwtSecret, undefined);
});
