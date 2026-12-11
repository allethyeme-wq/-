import test from 'node:test';
import assert from 'node:assert/strict';
import { isVisibleTo, statusOf, validateAnnouncement } from '../src/announcements/service.ts';
import { compareVersions } from '../src/common/semver.ts';
import { makeWorld } from './helpers/fixtures.ts';

const mins = (n: number) => n * 60 * 1000;

test('semver comparison', () => {
  assert.equal(compareVersions('1.2.3', '1.2.3'), 0);
  assert.ok((compareVersions('1.10.0', '1.9.9') as number) > 0);
  assert.ok((compareVersions('0.9.0', '1.0.0') as number) < 0);
  assert.equal(compareVersions('abc', '1.0.0'), null);
});

test('validation: required title, https urls, dates, versions, platforms', () => {
  const now = new Date('2026-12-11T10:00:00Z');
  const bad = (body: any, fragment: string) => {
    const r = validateAnnouncement(body, now);
    assert.equal(r.value, null);
    assert.ok(r.errors.some((e) => e.includes(fragment)), JSON.stringify(r.errors));
  };
  bad({}, 'title is required');
  bad({ title: 't', kind: 'popup' }, 'kind');
  bad({ title: 't', type: 'loud' }, 'type');
  bad({ title: 't', linkUrl: 'http://x.com' }, 'linkUrl');
  bad({ title: 't', imageUrl: 'ftp://x.com/a.png' }, 'imageUrl');
  bad({ title: 't', platforms: ['windows'] }, 'platform');
  bad({ title: 't', minAppVersion: '2', }, 'minAppVersion');
  bad({ title: 't', minAppVersion: '2.0.0', maxAppVersion: '1.0.0' }, 'minAppVersion must not');
  bad({ title: 't', publishAt: 'tomorrow-ish' }, 'publishAt');
  bad({ title: 't', publishAt: '2026-12-12T00:00:00Z', expiresAt: '2026-12-11T00:00:00Z' }, 'after publishAt');
  bad({ title: 't', extra: 1 }, 'unknown field');
  bad({ title: 't'.repeat(121) }, 'at most 120');
  const ok = validateAnnouncement({ title: ' مرحباً ' }, now);
  assert.equal(ok.value!.title, 'مرحباً');
  assert.equal(ok.value!.active, true);
  assert.equal(ok.value!.publishAt, now.toISOString());
});

test('status: paused / scheduled / live / expired', async () => {
  const w = await makeWorld();
  const now = w.clock.now();
  const mk = async (patch: any) => w.messages.create(w.actor, { title: 'T', ...patch });
  assert.equal((await mk({})).status, 'live');
  assert.equal((await mk({ active: false })).status, 'paused');
  assert.equal((await mk({ publishAt: new Date(now.getTime() + mins(60)).toISOString() })).status, 'scheduled');
  const exp = await mk({ expiresAt: new Date(now.getTime() + mins(10)).toISOString() });
  assert.equal(exp.status, 'live');
  w.clock.advance(mins(11));
  assert.equal(statusOf((await w.store.getAnnouncement(exp.id))!, w.clock.now()), 'expired');
});

test('public listing: only live, honours platform and app version, urgent first', async () => {
  const w = await makeWorld();
  await w.messages.create(w.actor, { title: 'info all' });
  await w.messages.create(w.actor, { title: 'urgent', type: 'urgent' });
  await w.messages.create(w.actor, { title: 'android only', platforms: ['android'] });
  await w.messages.create(w.actor, { title: 'new versions only', minAppVersion: '2.0.0' });
  await w.messages.create(w.actor, { title: 'old versions only', maxAppVersion: '0.9.9' });
  await w.messages.create(w.actor, { title: 'paused', active: false });
  await w.messages.create(w.actor, { title: 'later', publishAt: new Date(w.clock.now().getTime() + mins(5)).toISOString() });

  const titles = async (platform?: string, v?: string) => (await w.messages.listPublic(platform, v)).map((m) => m.title);
  assert.deepEqual(await titles('ios', '1.0.0'), ['urgent', 'info all']);
  assert.deepEqual((await titles('android', '1.0.0')).sort(), ['android only', 'info all', 'urgent']);
  assert.ok((await titles('ios', '2.1.0')).includes('new versions only'));
  assert.ok((await titles('ios', '0.5.0')).includes('old versions only'));
  assert.deepEqual(await titles(), ['urgent', 'info all'], 'no platform/version: only untargeted messages');
  w.clock.advance(mins(6));
  assert.ok((await titles('ios', '1.0.0')).includes('later'), 'scheduled message becomes visible at publish time');
});

test('public output never leaks admin fields', async () => {
  const w = await makeWorld();
  await w.messages.create(w.actor, { title: 'x' });
  const [m] = await w.messages.listPublic('ios', '1.0.0');
  assert.deepEqual(Object.keys(m).sort(), ['body', 'expiresAt', 'id', 'imageUrl', 'kind', 'linkUrl', 'publishAt', 'title', 'type']);
});

test('update is partial, re-validated, and can pause; remove deletes; both audited', async () => {
  const w = await makeWorld();
  const m = await w.messages.create(w.actor, { title: 'Hello', body: 'b' });
  const paused = await w.messages.update(w.actor, m.id, { active: false });
  assert.equal(paused.status, 'paused');
  assert.equal(paused.title, 'Hello');
  assert.equal((await w.messages.listPublic('ios', '1.0.0')).length, 0);
  await assert.rejects(w.messages.update(w.actor, m.id, { linkUrl: 'javascript:1' }), (e: any) => e.status === 400);
  await assert.rejects(w.messages.update(w.actor, 'missing', { title: 'x' }), (e: any) => e.status === 404);
  await w.messages.remove(w.actor, m.id);
  await assert.rejects(w.messages.get(m.id), (e: any) => e.status === 404);
  await assert.rejects(w.messages.remove(w.actor, m.id), (e: any) => e.status === 404);
  const actions = (await w.audit.list(10)).map((a) => a.action);
  assert.deepEqual(actions.slice(0, 3), ['message.delete', 'message.update', 'message.create']);
});

test('isVisibleTo requires a valid app version when the message targets versions', () => {
  const base: any = { active: true, publishAt: '2026-01-01T00:00:00.000Z', expiresAt: null, platforms: [], minAppVersion: '1.0.0', maxAppVersion: '' };
  const now = new Date('2026-12-11T00:00:00Z');
  assert.equal(isVisibleTo(base, now, 'ios', undefined), false);
  assert.equal(isVisibleTo(base, now, 'ios', 'garbage'), false);
  assert.equal(isVisibleTo(base, now, 'ios', '1.0.0'), true);
});
