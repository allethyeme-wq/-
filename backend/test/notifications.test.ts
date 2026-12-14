import test from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync } from 'node:crypto';
import { NoopProvider, FcmProvider } from '../src/notifications/provider.ts';
import { NotificationService, validateDevice, validateNotification } from '../src/notifications/service.ts';
import { makeWorld } from './helpers/fixtures.ts';

const T1 = 'a'.repeat(40);
const T2 = 'b'.repeat(40);
const T3 = 'c'.repeat(40);

test('device validation', () => {
  assert.throws(() => validateDevice({ token: 'short', platform: 'android' }));
  assert.throws(() => validateDevice({ token: T1, platform: 'windows' }));
  assert.throws(() => validateDevice({ token: 'x y'.repeat(20), platform: 'ios' }));
  assert.equal(validateDevice({ token: T1, platform: 'ios' }).appVersion, '');
});

test('notification validation', () => {
  assert.throws(() => validateNotification({}), /invalid/);
  assert.throws(() => validateNotification({ title: 't', linkUrl: 'http://x' }));
  assert.throws(() => validateNotification({ title: 't', platforms: ['web'] }));
  assert.throws(() => validateNotification({ title: 't', extra: 1 }));
  assert.throws(() => validateNotification({ title: 't', body: 'x'.repeat(241) }));
  assert.equal(validateNotification({ title: ' مرحباً ' }).title, 'مرحباً');
});

test('register is idempotent per token, unregister removes', async () => {
  const w = await makeWorld();
  const s = new NotificationService(w.store, w.clock, w.audit, new NoopProvider());
  await s.registerDevice({ token: T1, platform: 'android', appVersion: '1.0.0' });
  await s.registerDevice({ token: T1, platform: 'android', appVersion: '1.1.0' });
  await s.registerDevice({ token: T2, platform: 'ios' });
  assert.deepEqual(await s.stats(), { android: 1, ios: 1 });
  assert.equal((await w.store.listDevices()).find((d) => d.token === T1)!.appVersion, '1.1.0');
  await s.unregisterDevice({ token: T2 });
  assert.deepEqual(await s.stats(), { android: 1, ios: 0 });
});

test('send targets platforms, is recorded, audited and cannot be sent twice', async () => {
  const w = await makeWorld();
  const p = new NoopProvider();
  const s = new NotificationService(w.store, w.clock, w.audit, p);
  await s.registerDevice({ token: T1, platform: 'android' });
  await s.registerDevice({ token: T2, platform: 'ios' });
  const n = await s.create(w.actor, { title: 'تذكير', body: 'نص', platforms: ['android'] });
  assert.equal(n.status, 'draft');
  const done = await s.send(w.actor, n.id);
  assert.equal(done.status, 'sent');
  assert.equal(done.sent, 1);
  assert.deepEqual(p.calls[0].targets.map((t) => t.token), [T1]);
  await assert.rejects(() => s.send(w.actor, n.id), /already sent/);
  assert.ok((await w.store.listAudit(10)).some((a) => a.action === 'notification.send'));
  await assert.rejects(() => s.send(w.actor, '00000000-0000-4000-8000-000000000000'), /not found/i);
});

test('invalid tokens reported by the push service are pruned', async () => {
  const w = await makeWorld();
  const provider = { name: 'fake', async send() { return { sent: 1, failed: 1, invalidTokens: [T2] }; } };
  const s = new NotificationService(w.store, w.clock, w.audit, provider);
  await s.registerDevice({ token: T1, platform: 'android' });
  await s.registerDevice({ token: T2, platform: 'android' });
  const n = await s.create(w.actor, { title: 't' });
  const done = await s.send(w.actor, n.id);
  assert.equal(done.failed, 1);
  assert.deepEqual((await w.store.listDevices()).map((d) => d.token), [T1]);
});

test('FCM provider: signs a JWT, sends one request per token with a bearer, reuses the token, flags UNREGISTERED', async () => {
  const { privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const account = { project_id: 'proj', client_email: 'sa@proj.iam.gserviceaccount.com', private_key: privateKey.export({ type: 'pkcs8', format: 'pem' }).toString() };
  const calls: { url: string; body: string; headers: Record<string, string> }[] = [];
  const fetchFn = async (url: string, init: { method: string; headers: Record<string, string>; body: string }) => {
    calls.push({ url, body: init.body, headers: init.headers });
    if (url.includes('oauth2')) return { status: 200, json: async () => ({ access_token: 'AT', expires_in: 3600 }) };
    if (init.body.includes(T3)) return { status: 404, json: async () => ({ error: { details: [{ errorCode: 'UNREGISTERED' }] } }) };
    return { status: 200, json: async () => ({}) };
  };
  const f = new FcmProvider(account, fetchFn);
  const r = await f.send([{ platform: 'android', token: T1 }, { platform: 'ios', token: T3 }], { title: 'a', body: 'b', linkUrl: 'https://x.org' });
  assert.deepEqual(r, { sent: 1, failed: 1, invalidTokens: [T3] });
  const auth = calls[0];
  assert.match(auth.body, /grant_type=.*jwt-bearer&assertion=[\w-]+\.[\w-]+\.[\w-]+/);
  const sends = calls.filter((c) => c.url.includes('fcm.googleapis.com/v1/projects/proj/messages:send'));
  assert.equal(sends.length, 2);
  assert.equal(sends[0].headers.authorization, 'Bearer AT');
  assert.equal(JSON.parse(sends[0].body).message.data.link, 'https://x.org');
  await f.send([{ platform: 'android', token: T1 }], { title: 'a', body: 'b', linkUrl: '' });
  assert.equal(calls.filter((c) => c.url.includes('oauth2')).length, 1, 'access token reused');
});
