import test from 'node:test';
import assert from 'node:assert/strict';
import { hashPassword, passwordPolicyErrors, verifyPassword } from '../src/crypto/password.ts';
import { createAdmin } from '../src/auth/service.ts';
import { RateLimiter } from '../src/common/rate-limiter.ts';
import { FakeClock, makeWorld, STRONG } from './helpers/fixtures.ts';

const rejects = (p: Promise<unknown>, code: string) =>
  assert.rejects(p, (e: any) => e.code === code, `expected error code ${code}`);

test('password hashing: verifies, salts differ, wrong password fails', async () => {
  const a = await hashPassword(STRONG);
  const b = await hashPassword(STRONG);
  assert.notEqual(a, b);
  assert.match(a, /^scrypt\$32768\$8\$1\$/);
  assert.equal(await verifyPassword(STRONG, a), true);
  assert.equal(await verifyPassword('wrong-password-123', a), false);
  assert.equal(await verifyPassword(STRONG, 'garbage'), false);
});

test('password policy', () => {
  assert.ok(passwordPolicyErrors('short1A!', 'owner').length > 0);
  assert.ok(passwordPolicyErrors('aaaaaaaaaaaaaaaa', 'owner').length > 0);
  assert.ok(passwordPolicyErrors('Owner-Password-123', 'owner').some((e) => /username/.test(e)));
  assert.deepEqual(passwordPolicyErrors(STRONG, 'owner'), []);
});

test('createAdmin validates username/password/permissions and rejects duplicates', async () => {
  const w = await makeWorld();
  await assert.rejects(createAdmin(w.store, { username: 'x', password: STRONG }, w.clock), /username/);
  await assert.rejects(createAdmin(w.store, { username: 'second', password: 'weak' }, w.clock), /Password/);
  await assert.rejects(createAdmin(w.store, { username: 'second', password: STRONG, permissions: ['root'] }, w.clock), /permission/);
  await assert.rejects(createAdmin(w.store, { username: 'OWNER', password: STRONG }, w.clock), /exists/);
  assert.ok(!JSON.stringify([...w.store.admins.values()]).includes(STRONG), 'plaintext password must never be stored');
});

test('login succeeds (case-insensitive username) and returns usable tokens', async () => {
  const w = await makeWorld();
  const r = await w.auth.login(' OWNER ', STRONG, 'jest');
  assert.equal(r.admin.username, 'owner');
  const ctx = await w.auth.authenticate(r.tokens.accessToken);
  assert.equal(ctx.admin.id, w.admin.id);
  const stored = JSON.stringify([...w.store.sessions.values()]);
  assert.ok(!stored.includes(r.tokens.accessToken) && !stored.includes(r.tokens.refreshToken), 'tokens must be stored hashed only');
});

test('wrong password and unknown user give the same error', async () => {
  const w = await makeWorld();
  await rejects(w.auth.login('owner', 'Wrong-Password-1'), 'invalid_credentials');
  await rejects(w.auth.login('nobody', 'Wrong-Password-1'), 'invalid_credentials');
  await assert.rejects(w.auth.login('', ''), /required/);
  await assert.rejects(w.auth.login({}, []), /required/);
});

test('account locks after 5 failures, hides the lock, and unlocks after the lock time', async () => {
  const w = await makeWorld();
  for (let i = 0; i < 5; i++) await rejects(w.auth.login('owner', 'Wrong-Password-1'), 'invalid_credentials');
  // Even the correct password is refused while locked, with the same generic error.
  await rejects(w.auth.login('owner', STRONG), 'invalid_credentials');
  w.clock.advance(16 * 60 * 1000);
  const ok = await w.auth.login('owner', STRONG);
  assert.ok(ok.tokens.accessToken);
});

test('successful login resets the failure counter', async () => {
  const w = await makeWorld();
  for (let i = 0; i < 4; i++) await rejects(w.auth.login('owner', 'Wrong-Password-1'), 'invalid_credentials');
  await w.auth.login('owner', STRONG);
  for (let i = 0; i < 4; i++) await rejects(w.auth.login('owner', 'Wrong-Password-1'), 'invalid_credentials');
  await w.auth.login('owner', STRONG); // still not locked
});

test('access token expires; invalid tokens are rejected', async () => {
  const w = await makeWorld();
  const { tokens } = await w.auth.login('owner', STRONG);
  await w.auth.authenticate(tokens.accessToken);
  w.clock.advance(31 * 60 * 1000);
  await rejects(w.auth.authenticate(tokens.accessToken), 'token_expired');
  await rejects(w.auth.authenticate('nonsense'), 'invalid_token');
  await rejects(w.auth.authenticate(undefined), 'unauthorized');
});

test('refresh rotates tokens; the old access token stops working', async () => {
  const w = await makeWorld();
  const first = (await w.auth.login('owner', STRONG)).tokens;
  const second = (await w.auth.refresh(first.refreshToken)).tokens;
  assert.notEqual(second.accessToken, first.accessToken);
  assert.notEqual(second.refreshToken, first.refreshToken);
  await rejects(w.auth.authenticate(first.accessToken), 'invalid_token');
  await w.auth.authenticate(second.accessToken);
});

test('reusing an old refresh token ends the whole session', async () => {
  const w = await makeWorld();
  const first = (await w.auth.login('owner', STRONG)).tokens;
  const second = (await w.auth.refresh(first.refreshToken)).tokens;
  await rejects(w.auth.refresh(first.refreshToken), 'token_reuse');
  await rejects(w.auth.authenticate(second.accessToken), 'invalid_token');
  await rejects(w.auth.refresh(second.refreshToken), 'session_revoked');
});

test('refresh token expires after 30 days', async () => {
  const w = await makeWorld();
  const { tokens } = await w.auth.login('owner', STRONG);
  w.clock.advance(31 * 24 * 60 * 60 * 1000);
  await rejects(w.auth.refresh(tokens.refreshToken), 'session_expired');
});

test('logout revokes the session', async () => {
  const w = await makeWorld();
  const { tokens } = await w.auth.login('owner', STRONG);
  const ctx = await w.auth.authenticate(tokens.accessToken);
  await w.auth.logout(ctx);
  await rejects(w.auth.authenticate(tokens.accessToken), 'invalid_token');
  await rejects(w.auth.refresh(tokens.refreshToken), 'session_revoked');
});

test('disabled admin cannot log in or use existing tokens', async () => {
  const w = await makeWorld();
  const { tokens } = await w.auth.login('owner', STRONG);
  w.store.admins.get(w.admin.id)!.disabled = true;
  await rejects(w.auth.login('owner', STRONG), 'invalid_credentials');
  await rejects(w.auth.authenticate(tokens.accessToken), 'invalid_token');
});

test('permission checks are enforced per operation', async () => {
  const w = await makeWorld();
  await createAdmin(w.store, { username: 'reader', password: STRONG, permissions: ['config:read'] }, w.clock);
  const { tokens } = await w.auth.login('reader', STRONG);
  const ctx = await w.auth.authenticate(tokens.accessToken);
  w.auth.require(ctx, 'config:read');
  assert.throws(() => w.auth.require(ctx, 'config:write'), (e: any) => e.status === 403);
});

test('rate limiter blocks after the limit and resets after the window', () => {
  const clock = new FakeClock();
  const rl = new RateLimiter(3, 60_000, clock);
  for (let i = 0; i < 3; i++) assert.equal(rl.hit('ip').allowed, true);
  const blocked = rl.hit('ip');
  assert.equal(blocked.allowed, false);
  assert.ok(blocked.retryAfterSec >= 1 && blocked.retryAfterSec <= 60);
  assert.equal(rl.hit('other').allowed, true);
  clock.advance(60_001);
  assert.equal(rl.hit('ip').allowed, true);
});
