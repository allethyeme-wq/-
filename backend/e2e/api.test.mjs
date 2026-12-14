// End-to-end: the real built server (dist/main.js) against a real PostgreSQL.
import { spawn, execFileSync } from 'node:child_process';
import { once } from 'node:events';
import test, { before, after } from 'node:test';
import assert from 'node:assert/strict';

const PORT = 3911;
const BASE = `http://127.0.0.1:${PORT}`;
const DB = process.env.DATABASE_URL;
const PASS = 'Correct-Horse-9-Battery';
let server;
const logs = [];

const api = async (method, path, { body, token, headers } = {}) => {
  const res = await fetch(BASE + path, {
    method,
    headers: { ...(body ? { 'content-type': 'application/json' } : {}), ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  return { status: res.status, headers: res.headers, json: text ? JSON.parse(text) : null };
};

before(async () => {
  assert.ok(DB, 'DATABASE_URL must be set');
  const env = { ...process.env, DATABASE_URL: DB, PORT: String(PORT), NODE_ENV: 'test' };
  execFileSync('node', ['dist/cli.js', 'migrate'], { env, stdio: 'inherit' });
  execFileSync('node', ['dist/cli.js', 'create-admin'], { env: { ...env, ADMIN_USERNAME: 'owner', ADMIN_PASSWORD: PASS }, stdio: 'inherit' });
  server = spawn('node', ['dist/main.js'], { env });
  server.stdout.on('data', (d) => logs.push(String(d)));
  server.stderr.on('data', (d) => logs.push(String(d)));
  for (let i = 0; i < 60; i++) {
    try { if ((await fetch(`${BASE}/health`)).ok) return; } catch { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error('server did not start:\n' + logs.join(''));
});

after(() => { server?.kill('SIGTERM'); });

let token;
let refresh;

test('health', async () => {
  const r = await api('GET', '/health');
  assert.equal(r.status, 200);
  assert.equal(r.json.status, 'ok');
});

test('public config is served with defaults, ETag and 304', async () => {
  const r = await api('GET', '/v1/config');
  assert.equal(r.status, 200);
  assert.equal(r.json.version, 1);
  assert.equal(r.json.config.schema, 1);
  const etag = r.headers.get('etag');
  assert.ok(etag);
  const again = await fetch(`${BASE}/v1/config`, { headers: { 'if-none-match': etag } });
  assert.equal(again.status, 304);
});

test('admin endpoints reject anonymous and garbage tokens', async () => {
  assert.equal((await api('GET', '/v1/admin/config')).status, 401);
  assert.equal((await api('GET', '/v1/admin/config', { token: 'nope' })).status, 401);
  assert.equal((await api('PUT', '/v1/admin/config', { body: {} })).status, 401);
  assert.equal((await api('GET', '/v1/admin/audit')).status, 401);
});

test('login: wrong password 401 with generic error; correct works', async () => {
  const bad = await api('POST', '/v1/admin/auth/login', { body: { username: 'owner', password: 'Wrong-Password-1' } });
  assert.equal(bad.status, 401);
  assert.equal(bad.json.error.code, 'invalid_credentials');
  const ghost = await api('POST', '/v1/admin/auth/login', { body: { username: 'ghost', password: 'Wrong-Password-1' } });
  assert.deepEqual(ghost.json, bad.json);
  const ok = await api('POST', '/v1/admin/auth/login', { body: { username: 'owner', password: PASS } });
  assert.equal(ok.status, 200);
  token = ok.json.tokens.accessToken;
  refresh = ok.json.tokens.refreshToken;
  const me = await api('GET', '/v1/admin/me', { token });
  assert.equal(me.json.admin.username, 'owner');
});

test('malformed JSON and oversized bodies are rejected cleanly', async () => {
  const res = await fetch(`${BASE}/v1/admin/auth/login`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: '{bad' });
  assert.equal(res.status, 400);
  const big = await fetch(`${BASE}/v1/admin/auth/login`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ x: 'a'.repeat(300_000) }) });
  assert.equal(big.status, 413);
});

test('admin change reaches the public endpoint; stale base is 409; invalid is 400', async () => {
  const cur = (await api('GET', '/v1/admin/config', { token })).json;
  const cfg = structuredClone(cur.config);
  cfg.sections.poetry.enabled = false;
  cfg.themes.enabled = ['white', 'ramadan'];
  cfg.texts['developer.title'] = 'عن المطور';
  cfg.maintenance = { enabled: false, message: '' };
  const put = await api('PUT', '/v1/admin/config', { token, body: { config: cfg, baseVersion: cur.version, note: 'e2e' } });
  assert.equal(put.status, 200, JSON.stringify(put.json));
  assert.equal(put.json.version, 2);

  const pub = await api('GET', '/v1/config');
  assert.equal(pub.json.version, 2);
  assert.equal(pub.json.config.sections.poetry.enabled, false);
  assert.deepEqual(pub.json.config.themes.enabled, ['white', 'ramadan']);
  assert.equal(pub.json.config.texts['developer.title'], 'عن المطور');

  const stale = await api('PUT', '/v1/admin/config', { token, body: { config: cfg, baseVersion: 1 } });
  assert.equal(stale.status, 409);
  const bad = structuredClone(cfg); bad.motion.overrides.button = 1;
  const inv = await api('PUT', '/v1/admin/config', { token, body: { config: bad, baseVersion: 2 } });
  assert.equal(inv.status, 400);
  assert.equal((await api('GET', '/v1/config')).json.version, 2, 'failed writes changed nothing');
});

test('concurrent writers: exactly one wins (database-level serialisation)', async () => {
  const cur = (await api('GET', '/v1/admin/config', { token })).json;
  const mk = (n) => { const c = structuredClone(cur.config); c.texts[`race.${n}`] = String(n); return api('PUT', '/v1/admin/config', { token, body: { config: c, baseVersion: cur.version } }); };
  const results = await Promise.all([mk(1), mk(2), mk(3), mk(4), mk(5)]);
  const codes = results.map((r) => r.status).sort();
  assert.deepEqual(codes, [200, 409, 409, 409, 409]);
  assert.equal((await api('GET', '/v1/config')).json.version, cur.version + 1);
});

test('versions list, version detail, rollback appends a new version', async () => {
  const list = (await api('GET', '/v1/admin/config/versions', { token })).json.versions;
  assert.equal(list[0].version, 3);
  const v1 = (await api('GET', '/v1/admin/config/versions/1', { token })).json;
  assert.equal(v1.config.sections.poetry.enabled, true);
  assert.equal((await api('GET', '/v1/admin/config/versions/999', { token })).status, 404);
  assert.equal((await api('GET', '/v1/admin/config/versions/abc', { token })).status, 400);
  const rb = await api('POST', '/v1/admin/config/rollback', { token, body: { toVersion: 1 } });
  assert.equal(rb.status, 200);
  assert.equal(rb.json.version, 4);
  const pub = (await api('GET', '/v1/config')).json;
  assert.equal(pub.version, 4);
  assert.equal(pub.config.sections.poetry.enabled, true);
  assert.equal(pub.config.themes.enabled, null);
  assert.equal((await api('GET', '/v1/admin/config/versions', { token })).json.versions.length, 4, 'history kept');
});

test('messages: create, public filtering, pause, delete', async () => {
  const mk = await api('POST', '/v1/admin/messages', { token, body: { title: 'تنبيه', body: 'نص', type: 'warning' } });
  assert.equal(mk.status, 201, JSON.stringify(mk.json));
  const android = await api('POST', '/v1/admin/messages', { token, body: { title: 'android only', platforms: ['android'] } });
  const pub = async (p) => (await api('GET', `/v1/messages?platform=${p}&appVersion=1.0.0`)).json.messages.map((m) => m.title);
  assert.deepEqual((await pub('ios')).sort(), ['تنبيه']);
  assert.deepEqual((await pub('android')).sort(), ['android only', 'تنبيه']);
  assert.equal((await api('POST', '/v1/admin/messages', { token, body: { title: 'x', linkUrl: 'http://insecure' } })).status, 400);
  await api('PATCH', `/v1/admin/messages/${mk.json.id}`, { token, body: { active: false } });
  assert.deepEqual(await pub('ios'), []);
  assert.equal((await api('DELETE', `/v1/admin/messages/${android.json.id}`, { token })).status, 204);
  assert.equal((await api('GET', `/v1/admin/messages/${android.json.id}`, { token })).status, 404);
  assert.equal((await api('GET', '/v1/admin/messages/not-a-uuid', { token })).status, 404);
});

test('audit log records the changes', async () => {
  const entries = (await api('GET', '/v1/admin/audit', { token })).json.entries;
  const actions = entries.map((e) => e.action);
  for (const a of ['config.update', 'config.rollback', 'message.create', 'message.update', 'message.delete']) assert.ok(actions.includes(a), `missing ${a}`);
  assert.ok(entries.every((e) => e.adminUsername === 'owner'));
});

test('refresh rotates; reuse of the old refresh token kills the session; logout works', async () => {
  const r1 = await api('POST', '/v1/admin/auth/refresh', { body: { refreshToken: refresh } });
  assert.equal(r1.status, 200);
  const t2 = r1.json.tokens;
  assert.equal((await api('GET', '/v1/admin/me', { token })).status, 401, 'old access token dead');
  const reuse = await api('POST', '/v1/admin/auth/refresh', { body: { refreshToken: refresh } });
  assert.equal(reuse.status, 401);
  assert.equal((await api('GET', '/v1/admin/me', { token: t2.accessToken })).status, 401, 'session revoked after reuse');

  const login = await api('POST', '/v1/admin/auth/login', { body: { username: 'owner', password: PASS } });
  const t3 = login.json.tokens.accessToken;
  assert.equal((await api('POST', '/v1/admin/auth/logout', { token: t3 })).status, 204);
  assert.equal((await api('GET', '/v1/admin/me', { token: t3 })).status, 401);
});

test('push: devices register publicly; notifications need a permission, send once, stats count devices (real Postgres)', async () => {
  const T1 = 'e2e-android-token-'.padEnd(40, 'x');
  const T2 = 'e2e-ios-token-'.padEnd(40, 'y');
  assert.equal((await api('POST', '/v1/devices', { body: { token: T1, platform: 'android', appVersion: '1.0.0' } })).status, 204);
  assert.equal((await api('POST', '/v1/devices', { body: { token: T1, platform: 'android', appVersion: '1.0.1' } })).status, 204);
  assert.equal((await api('POST', '/v1/devices', { body: { token: T2, platform: 'ios' } })).status, 204);
  assert.equal((await api('POST', '/v1/devices', { body: { token: 'short', platform: 'ios' } })).status, 400);
  assert.equal((await api('GET', '/v1/admin/notifications')).status, 401);
  const lg = await api('POST', '/v1/admin/auth/login', { body: { username: 'owner', password: PASS } });
  assert.equal(lg.status, 200, JSON.stringify(lg.json));
  const token = lg.json.tokens.accessToken;
  const c = await api('POST', '/v1/admin/notifications', { token, body: { title: 'اختبار', body: 'نص', platforms: ['android'] } });
  assert.equal(c.status, 201);
  const sent = await api('POST', `/v1/admin/notifications/${c.json.id}/send`, { token });
  assert.equal(sent.status, 201);
  assert.equal(sent.json.status, 'sent');
  assert.equal(sent.json.sent, 1);
  assert.equal((await api('POST', `/v1/admin/notifications/${c.json.id}/send`, { token })).status, 409);
  const l = await api('GET', '/v1/admin/notifications', { token });
  assert.equal(l.json.devices.android, 1);
  assert.equal(l.json.devices.ios, 1);
  assert.equal((await api('DELETE', '/v1/devices', { body: { token: T2 } })).status, 204);
});

test('the account locks after repeated failures', async () => {
  for (let i = 0; i < 5; i++) await api('POST', '/v1/admin/auth/login', { body: { username: 'owner', password: 'Wrong-Password-1' } });
  const r = await api('POST', '/v1/admin/auth/login', { body: { username: 'owner', password: PASS } });
  assert.equal(r.status, 401, 'locked even for the right password');
});

test('login endpoint is rate limited', async () => {
  let limited = false;
  for (let i = 0; i < 40 && !limited; i++) {
    const r = await api('POST', '/v1/admin/auth/login', { body: { username: 'x', password: 'y' } });
    if (r.status === 429) { limited = true; assert.ok(r.headers.get('retry-after')); }
  }
  assert.ok(limited);
});

test('unknown route is a JSON 404 and no secrets leak in responses/logs', async () => {
  const r = await api('GET', '/v1/nope');
  assert.equal(r.status, 404);
  assert.equal(r.json.error.code, 'not_found');
  assert.ok(!logs.join('').includes(PASS), 'password must never appear in logs');
});
