#!/usr/bin/env node
// Post-deploy check: disabling a reciter from the dashboard API reaches the public
// config the app reads, and the change can be reverted. Credentials come ONLY from
// the environment (never stored in the repo).
//   API_BASE=https://host ADMIN_USER=... ADMIN_PASS=... node tools/e2e/reciter_toggle.mjs [reciterMasad]
import assert from 'node:assert/strict';

const base = (process.env.API_BASE ?? '').replace(/\/$/, '');
const { ADMIN_USER, ADMIN_PASS } = process.env;
const flag = process.argv[2] ?? 'reciterMasad';
if (!base || !ADMIN_USER || !ADMIN_PASS) {
  console.error('Set API_BASE, ADMIN_USER, ADMIN_PASS');
  process.exit(2);
}

async function call(path, { method = 'GET', body, token } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { 'content-type': 'application/json', ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let json; try { json = JSON.parse(text); } catch { json = null; }
  if (!res.ok) throw new Error(`${method} ${path} -> ${res.status} ${text.slice(0, 200)}`);
  return json;
}
const step = (n, ok) => console.log(`ok   ${n}${ok ? ` (${ok})` : ''}`);

const login = await call('/v1/admin/auth/login', { method: 'POST', body: { username: ADMIN_USER, password: ADMIN_PASS } });
const token = login.tokens?.accessToken ?? login.accessToken;
assert.ok(token, 'no access token'); step('login');

let restored = false;
try {
  const cur = await call('/v1/admin/config', { token });
  const cfg = cur.config; const v0 = cur.version;
  const was = cfg.features?.[flag];
  assert.equal(typeof was, 'boolean', `feature ${flag} unknown to server`);
  step('read config', `version ${v0}, ${flag}=${was}`);

  // 0) enable (reciters ship disabled), confirm the app-facing config shows it
  const on = structuredClone(cfg); on.features[flag] = true;
  const putOn = await call('/v1/admin/config', { method: 'PUT', token, body: { config: on, baseVersion: v0, note: `e2e: enable ${flag}` } });
  const vOn = putOn.version ?? (v0 + 1);
  assert.equal((await call('/v1/config')).config.features[flag], true, 'enable did not reach public config');
  step('enable published', `version ${vOn}`);

  // 1) disable
  const off = structuredClone(cfg); off.features[flag] = false;
  const put = await call('/v1/admin/config', { method: 'PUT', token, body: { config: off, baseVersion: vOn, note: `e2e: disable ${flag}` } });
  const v1 = put.version ?? (vOn + 1);
  step('disable published', `version ${v1}`);

  // 2) the public config (what the app reads) shows it disabled
  const pub = await call('/v1/config');
  assert.equal(pub.config.features[flag], false, 'public config still enables the reciter');
  step('public /v1/config shows disabled');

  // 3) stale baseVersion is rejected (concurrency safety)
  await assert.rejects(call('/v1/admin/config', { method: 'PUT', token, body: { config: off, baseVersion: v0 } }), /409/);
  step('stale write rejected (409)');

  // 4) revert by rollback to the original version (creates a new version, history kept)
  await call('/v1/admin/config/rollback', { method: 'POST', token, body: { toVersion: v0, note: `e2e: restore ${flag}` } });
  restored = true;
  const pub2 = await call('/v1/config');
  assert.equal(pub2.config.features[flag], was, 'rollback did not restore');
  step('rollback restored original value');

  const audit = await call('/v1/admin/audit?limit=10', { token });
  assert.ok(JSON.stringify(audit).includes('config'), 'no audit entry');
  step('audit log recorded the changes');
} finally {
  if (!restored) console.error(`WARNING: ${flag} may still be disabled — restore it from the dashboard (versions page).`);
  await call('/v1/admin/auth/logout', { method: 'POST', token }).catch(() => {});
}
console.log('PASS');
